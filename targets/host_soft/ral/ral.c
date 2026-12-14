/* SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0 */
/* MECHA — alvo host_soft: RAL em software, sem GPU e sem dependencia externa.
 *
 * Contrato: src/core/include/mecha/mecha_ral.h
 * Norma:   targets/host_soft/mecha.gds (tile/sprite, chunky 8bpp, 320x240)
 *          docs/adr/0003-ral-link-time.md (uma definicao de mecha_ral por binario)
 *
 * Toda constante de hardware vem de mecha_caps.h, gerado do .ads/.gds. O #if abaixo
 * existe exatamente para que uma divergencia entre o .gds e este arquivo falhe o build.
 */
#include "ral.h"

#include <mecha_caps.h>

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#if MECHA_VIDEO_WIDTH_PX != MECHA_HOST_SOFT_WIDTH
#error "mecha.gds declara largura diferente da RAL de host_soft"
#endif
#if MECHA_VIDEO_HEIGHT_PX != MECHA_HOST_SOFT_HEIGHT
#error "mecha.gds declara altura diferente da RAL de host_soft"
#endif
#if MECHA_VIDEO_PALETTE_ENTRIES != 256
#error "host_soft assume paleta de 256 entradas (8bpp)"
#endif

#define PLANE_COUNT 2u
#define MAP_ENTRIES (MECHA_HOST_SOFT_MAP_COLS * MECHA_HOST_SOFT_MAP_ROWS)
#define MAP_PIXEL_W (MECHA_HOST_SOFT_MAP_COLS * 8)
#define MAP_PIXEL_H (MECHA_HOST_SOFT_MAP_ROWS * 8)
#define TILE_INDEX_MASK 0x03FFu
#define FLAG_HFLIP 0x4000u
#define FLAG_VFLIP 0x8000u

static uint8_t g_framebuffer[MECHA_HOST_SOFT_WIDTH * MECHA_HOST_SOFT_HEIGHT];
static uint8_t g_tiles[MECHA_HOST_SOFT_TILES * MECHA_HOST_SOFT_TILE_BYTES];
static uint16_t g_map[PLANE_COUNT][MAP_ENTRIES];
static mecha_rgb8 g_palette[256];
static mecha_sprite_cmd g_sprites[MECHA_HOST_SOFT_SPRITES];

static uint16_t g_sprite_count;
static int16_t g_scroll_x[PLANE_COUNT];
static int16_t g_scroll_y[PLANE_COUNT];
static uint32_t g_frame;
static mecha_input_state g_previous_input;
static int g_initialized;

/* ------------------------------------------------------------------------- */
/* Utilitarios                                                               */
/* ------------------------------------------------------------------------- */

static void mecha_host_soft_debug_write(const char *text, uint16_t byte_count)
{
  if (text == NULL || byte_count == 0U) {
    return;
  }
  (void)fwrite(text, 1U, (size_t)byte_count, stderr);
}

static void mecha_host_soft_fatal(const char *expression, const char *file, uint32_t line)
{
  (void)fprintf(stderr, "mecha_ral_fatal: %s (%s:%lu)\n",
                expression != NULL ? expression : "?",
                file != NULL ? file : "?",
                (unsigned long)line);
  abort();
}

/* Normaliza o scroll para [0, tamanho do mapa): com isso o calculo de tile nunca
 * precisa lidar com negativo, que em C e divisao com truncamento (armadilha). */
static int16_t wrap_scroll(int16_t value, int32_t extent_px)
{
  int32_t wrapped = (int32_t)value % extent_px;
  if (wrapped < 0) {
    wrapped += extent_px;
  }
  return (int16_t)wrapped;
}

static void clear_framebuffer(void)
{
  (void)memset(g_framebuffer, 0, sizeof g_framebuffer);
}

/* ------------------------------------------------------------------------- */
/* Composicao                                                                */
/* ------------------------------------------------------------------------- */

static void draw_plane(uint8_t plane_index)
{
  const uint16_t *map = g_map[plane_index];
  const int32_t scroll_x = (int32_t)g_scroll_x[plane_index];
  const int32_t scroll_y = (int32_t)g_scroll_y[plane_index];

  for (int32_t y = 0; y < MECHA_HOST_SOFT_HEIGHT; y++) {
    const int32_t world_y = y + scroll_y;
    /* O mapa repete: sem o modulo, a coluna 64 le a linha seguinte e a imagem
     * cisalha em diagonal; perto da ultima linha o indice passa do array. */
    const int32_t tile_row = (world_y / 8) % MECHA_HOST_SOFT_MAP_ROWS;
    const int32_t pixel_row = world_y % 8;

    for (int32_t x = 0; x < MECHA_HOST_SOFT_WIDTH; x++) {
      const int32_t world_x = x + scroll_x;
      const int32_t tile_col = (world_x / 8) % MECHA_HOST_SOFT_MAP_COLS;
      int32_t pixel_col = world_x % 8;

      const uint16_t entry = map[(uint32_t)(tile_row * MECHA_HOST_SOFT_MAP_COLS + tile_col)];
      int32_t source_row = pixel_row;
      if ((entry & FLAG_VFLIP) != 0U) {
        source_row = 7 - pixel_row;
      }
      if ((entry & FLAG_HFLIP) != 0U) {
        pixel_col = 7 - pixel_col;
      }

      const uint32_t tile = (uint32_t)(entry & TILE_INDEX_MASK);
      const uint8_t value =
          g_tiles[tile * MECHA_HOST_SOFT_TILE_BYTES + (uint32_t)(source_row * 8 + pixel_col)];

      if (value != 0U) {
        g_framebuffer[(uint32_t)(y * MECHA_HOST_SOFT_WIDTH + x)] = value;
      }
    }
  }
}

static void draw_sprite(const mecha_sprite_cmd *command)
{
  const int32_t width_px = command->size_tiles.width_px;
  const int32_t height_px = command->size_tiles.height_px;
  if (width_px <= 0 || height_px <= 0) {
    return;
  }

  const int32_t tiles_wide = width_px / 8;

  for (int32_t dy = 0; dy < height_px; dy++) {
    const int32_t screen_y = (int32_t)command->y_px + dy;
    if (screen_y < 0 || screen_y >= MECHA_HOST_SOFT_HEIGHT) {
      continue;
    }

    int32_t source_row = dy % 8;
    if (command->flip_v) {
      source_row = 7 - source_row;
    }
    const int32_t tile_row = dy / 8;

    for (int32_t dx = 0; dx < width_px; dx++) {
      const int32_t screen_x = (int32_t)command->x_px + dx;
      if (screen_x < 0 || screen_x >= MECHA_HOST_SOFT_WIDTH) {
        continue;
      }

      int32_t source_col = dx % 8;
      if (command->flip_h) {
        source_col = 7 - source_col;
      }
      const int32_t tile_col = dx / 8;

      const uint32_t tile = (uint32_t)command->tileset.first_tile +
                            (uint32_t)command->tile_start +
                            (uint32_t)(tile_row * tiles_wide + tile_col);
      if (tile >= MECHA_HOST_SOFT_TILES) {
        continue;
      }

      const uint8_t value =
          g_tiles[tile * MECHA_HOST_SOFT_TILE_BYTES + (uint32_t)(source_row * 8 + source_col)];
      if (value != 0U) {
        g_framebuffer[(uint32_t)(screen_y * MECHA_HOST_SOFT_WIDTH + screen_x)] = value;
      }
    }
  }
}

/* ------------------------------------------------------------------------- */
/* Contrato                                                                  */
/* ------------------------------------------------------------------------- */

static void mecha_host_soft_init(const mecha_boot_config *config)
{
  (void)config;
  if (g_initialized) {
    return;
  }

  clear_framebuffer();
  (void)memset(g_tiles, 0, sizeof g_tiles);
  (void)memset(g_map, 0, sizeof g_map);
  (void)memset(g_palette, 0, sizeof g_palette);
  (void)memset(g_sprites, 0, sizeof g_sprites);
  (void)memset(&g_previous_input, 0, sizeof g_previous_input);

  g_sprite_count = 0U;
  g_frame = 0U;
  for (uint8_t plane = 0U; plane < PLANE_COUNT; plane++) {
    g_scroll_x[plane] = 0;
    g_scroll_y[plane] = 0;
  }
  g_initialized = 1;
}

static void mecha_host_soft_shutdown(void)
{
  g_initialized = 0;
}

static void mecha_host_soft_video_begin_frame(void)
{
  clear_framebuffer();
}

static void mecha_host_soft_video_end_frame(void)
{
  for (uint8_t plane = 0U; plane < PLANE_COUNT; plane++) {
    draw_plane(plane);
  }
  for (uint16_t index = 0U; index < g_sprite_count; index++) {
    draw_sprite(&g_sprites[index]);
  }
}

static void mecha_host_soft_video_wait_vblank(void)
{
  g_frame++;
}

static void mecha_host_soft_video_upload_tiles(mecha_vram_slot slot, const void *data,
                                               uint32_t byte_count)
{
  if (data == NULL || slot != 0U) {
    return;
  }
  if (byte_count > sizeof g_tiles) {
    byte_count = (uint32_t)sizeof g_tiles;
  }
  (void)memcpy(g_tiles, data, (size_t)byte_count);
}

static void mecha_host_soft_video_set_palette(mecha_vram_slot slot, const mecha_rgb8 *colors,
                                              uint16_t color_count)
{
  if (colors == NULL || slot != 0U) {
    return;
  }
  if (color_count > 256U) {
    color_count = 256U;
  }
  (void)memcpy(g_palette, colors, (size_t)color_count * sizeof(mecha_rgb8));
}

static void mecha_host_soft_video_set_plane_scroll(mecha_plane_id plane, int16_t x_px, int16_t y_px)
{
  if (plane >= PLANE_COUNT) {
    return;
  }
  g_scroll_x[plane] = wrap_scroll(x_px, MAP_PIXEL_W);
  g_scroll_y[plane] = wrap_scroll(y_px, MAP_PIXEL_H);
}

static void mecha_host_soft_video_upload_map(mecha_plane_id plane, const void *entries,
                                             uint16_t entry_count)
{
  if (entries == NULL || plane >= PLANE_COUNT) {
    return;
  }
  if (entry_count > MAP_ENTRIES) {
    entry_count = (uint16_t)MAP_ENTRIES;
  }
  (void)memcpy(g_map[plane], entries, (size_t)entry_count * sizeof(uint16_t));
}

static void mecha_host_soft_video_clear_sprites(void)
{
  g_sprite_count = 0U;
}

static void mecha_host_soft_video_draw_sprite(const mecha_sprite_cmd *command)
{
  if (command == NULL || g_sprite_count >= MECHA_HOST_SOFT_SPRITES) {
    return;
  }
  g_sprites[g_sprite_count] = *command;
  g_sprite_count++;
}

static uint32_t mecha_host_soft_time_frame_count(void)
{
  return g_frame;
}

/* Input sintetico e DETERMINISTICO: depende so do contador de frame. Serve para
 * provar edge detection em CI, nao para jogar. */
static void mecha_host_soft_input_poll(mecha_input_state *out_state)
{
  if (out_state == NULL) {
    return;
  }

  uint16_t down = 0U;
  if ((g_frame / 30U) % 2U == 0U) {
    down = (uint16_t)(down | 0x0001U); /* botao 0 */
  }
  if (g_frame % 120U >= 60U) {
    down = (uint16_t)(down | 0x0002U); /* botao 1 */
  }

  out_state->axis_x = 0;
  out_state->axis_y = 0;
  out_state->buttons_down = down;
  out_state->buttons_pressed = (uint16_t)(down & ~g_previous_input.buttons_down);
  out_state->buttons_released = (uint16_t)(~down & g_previous_input.buttons_down);

  g_previous_input.buttons_down = down;
}

/* host_soft nao declara capability de audio: o core nao deve chamar. Registrar um
 * no-op seria audio silencioso; aqui o silencio e explicito no contrato do alvo. */
static void mecha_host_soft_audio_submit(const mecha_audio_cmd *commands, uint16_t command_count)
{
  (void)commands;
  (void)command_count;
}

const mecha_ral_t mecha_ral = {
    .target_id = "mecha.host_soft",
    .video_base_resolution = { .width_px = MECHA_HOST_SOFT_WIDTH,
                               .height_px = MECHA_HOST_SOFT_HEIGHT },
    .video_scanlines_per_frame = MECHA_HOST_SOFT_HEIGHT,
    .sprite_max_per_scanline = 240U,
    .palette_entries = 256U,

    .init = mecha_host_soft_init,
    .shutdown = mecha_host_soft_shutdown,

    .video_begin_frame = mecha_host_soft_video_begin_frame,
    .video_end_frame = mecha_host_soft_video_end_frame,
    .video_wait_vblank = mecha_host_soft_video_wait_vblank,
    .video_upload_tiles = mecha_host_soft_video_upload_tiles,
    .video_set_palette = mecha_host_soft_video_set_palette,
    .video_set_plane_scroll = mecha_host_soft_video_set_plane_scroll,
    .video_upload_map = mecha_host_soft_video_upload_map,
    .video_clear_sprites = mecha_host_soft_video_clear_sprites,
    .video_draw_sprite = mecha_host_soft_video_draw_sprite,

    .time_frame_count = mecha_host_soft_time_frame_count,
    .input_poll = mecha_host_soft_input_poll,
    .audio_submit = mecha_host_soft_audio_submit,

    .debug_write = mecha_host_soft_debug_write,
    .fatal = mecha_host_soft_fatal,
};

/* ------------------------------------------------------------------------- */
/* API extra (drivers de teste)                                              */
/* ------------------------------------------------------------------------- */

const uint8_t *mecha_host_soft_framebuffer(void)
{
  return g_framebuffer;
}

uint32_t mecha_host_soft_framebuffer_hash(void)
{
  uint32_t hash = 2166136261UL;
  for (size_t index = 0U; index < sizeof g_framebuffer; index++) {
    hash ^= (uint32_t)g_framebuffer[index];
    hash *= 16777619UL;
  }
  return hash;
}
