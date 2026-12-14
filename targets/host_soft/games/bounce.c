/* SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0 */
/* MECHA — jogo de referencia (freestanding).
 *
 * Prova que a API portatil funciona: tileset, paleta, mapa, scroll e sprite, tudo por
 * nome de capability (MECHA_PLANE_*, MECHA_VRAM_SLOT_*), nunca por indice magico.
 */
#include "bounce.h"

#include <mecha/tile.h>
#include <mecha_caps.h>

#define TILE_BYTES 64
#define TILE_COUNT 6
#define MAP_COLS 64
#define MAP_ROWS 32
#define MAP_ENTRIES (MAP_COLS * MAP_ROWS)

/* Tile 0 e VAZIO (todos os pixels 0 = transparente). Isso importa: um plano cujo
 * mapa nunca foi carregado fica todo zero, ou seja, tile 0 em todo lugar. Se tile 0
 * fosse opaco, o plano B apagaria o plano A — foi exatamente o bug que a revisao de
 * 2026-12 encontrou (o jogo "funcionava" e a imagem estava errada). */
#define TILE_EMPTY 0
#define TILE_BRICK 1
#define TILE_SOLID 2
#define TILE_PLAYER_BASE 3

static uint8_t g_tileset_data[TILE_COUNT * TILE_BYTES];
static uint16_t g_map[MAP_ENTRIES];
static mecha_tileset_handle g_tileset;

static int16_t g_player_x;
static int16_t g_player_y;
static int16_t g_velocity_x;
static int16_t g_velocity_y;
static int16_t g_scroll_x;

static const mecha_rgb8 g_palette[4] = {
    { 0U, 0U, 0U, 0U },       /* 0: transparente */
    { 200U, 90U, 40U, 255U }, /* 1: tijolo */
    { 60U, 70U, 110U, 255U }, /* 2: solido */
    { 240U, 220U, 90U, 255U } /* 3: jogador */
};

/* Tiles 8x8 em chunky 8bpp, gerados por codigo: sem asset, sem I/O. */
static void build_tiles(void)
{
  for (uint32_t tile = 0U; tile < TILE_COUNT; tile++) {
    uint8_t *base = &g_tileset_data[tile * TILE_BYTES];
    for (uint32_t pixel = 0U; pixel < TILE_BYTES; pixel++) {
      uint32_t x = pixel % 8U;
      uint32_t y = pixel / 8U;
      uint8_t value = 0U;

      if (tile == TILE_EMPTY) {
        value = 0U;
      } else if (tile == TILE_BRICK) {
        value = ((y % 4U) == 0U || (x % 4U) == 0U) ? 1U : 0U;
      } else if (tile == TILE_SOLID) {
        value = 2U;
      } else if (tile >= TILE_PLAYER_BASE) {
        /* Corpo do jogador em 2x2 tiles; cantos transparentes. */
        const int32_t corner = (int32_t)(x == 0U || x == 7U) + (int32_t)(y == 0U || y == 7U);
        value = (corner == 2) ? 0U : 3U;
      }
      base[pixel] = value;
    }
  }
}

void bounce_init(void)
{
  build_tiles();

  for (uint32_t index = 0U; index < MAP_ENTRIES; index++) {
    const uint32_t column = index % MAP_COLS;
    const uint32_t row = index / MAP_COLS;
    const uint16_t tile = (row == 0U || row == (MAP_ROWS - 1U) || column == 0U ||
                           column == (MAP_COLS - 1U))
                              ? TILE_SOLID
                              : TILE_BRICK;
    g_map[index] = tile;
  }

  g_player_x = 140;
  g_player_y = 100;
  g_velocity_x = 2;
  g_velocity_y = 1;
  g_scroll_x = 0;

  /* Plano B explicito: mapa vazio. Nao confiar que "nao carregado" seja inofensivo. */
  {
    uint16_t empty_map[MAP_ENTRIES];
    for (uint32_t index = 0U; index < MAP_ENTRIES; index++) {
      empty_map[index] = TILE_EMPTY;
    }
    mecha_tile_map_load(MECHA_PLANE_BACKGROUND_B, empty_map, (uint16_t)MAP_ENTRIES);
  }

  g_tileset = mecha_tile_tileset_load(MECHA_VRAM_SLOT_TILE_AREA, g_tileset_data,
                                      (uint32_t)sizeof g_tileset_data, TILE_PLAYER_BASE,
                                      (uint16_t)(TILE_COUNT - TILE_PLAYER_BASE));
  mecha_tile_palette_set(MECHA_VRAM_SLOT_PALETTE, g_palette,
                         (uint16_t)(sizeof g_palette / sizeof g_palette[0]));
  mecha_tile_map_load(MECHA_PLANE_BACKGROUND_A, g_map, (uint16_t)MAP_ENTRIES);
}

void bounce_frame(const mecha_input_state *input)
{
  if (input != NULL && (input->buttons_down & 0x0001U) != 0U) {
    /* Botao segurado acelera: prova que o input chega ao jogo. */
    g_velocity_x = (int16_t)(g_velocity_x > 0 ? 3 : -3);
  }

  g_player_x = (int16_t)(g_player_x + g_velocity_x);
  g_player_y = (int16_t)(g_player_y + g_velocity_y);

  if (g_player_x < 8 || g_player_x > 296) {
    g_velocity_x = (int16_t)(-g_velocity_x);
    g_player_x = (int16_t)(g_player_x < 8 ? 8 : 296);
  }
  if (g_player_y < 8 || g_player_y > 216) {
    g_velocity_y = (int16_t)(-g_velocity_y);
    g_player_y = (int16_t)(g_player_y < 8 ? 8 : 216);
  }

  g_scroll_x = (int16_t)((g_player_x * 3) / 2);

  mecha_tile_plane_set_scroll(MECHA_PLANE_BACKGROUND_A, g_scroll_x, 0);

  mecha_tile_sprite_clear();
  {
    mecha_sprite_cmd cmd;
    cmd.x_px = g_player_x;
    cmd.y_px = g_player_y;
    cmd.tileset = g_tileset;
    cmd.tile_start = 0U;
    cmd.size_tiles.width_px = 16;
    cmd.size_tiles.height_px = 16;
    cmd.palette = 0U;
    cmd.priority = 1U;
    cmd.flip_h = g_velocity_x < 0;
    cmd.flip_v = false;
    mecha_tile_sprite_draw(&cmd);
  }
}

int16_t bounce_player_x(void)
{
  return g_player_x;
}

int16_t bounce_player_y(void)
{
  return g_player_y;
}

int16_t bounce_scroll_x(void)
{
  return g_scroll_x;
}
