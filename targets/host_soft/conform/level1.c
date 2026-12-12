/* SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0 */
/* MECHA — conformidade nivel 1 do alvo host_soft.
 *
 * Exercita o contrato da RAL de ponta a ponta: init, upload de tile, paleta, mapa,
 * scroll, sprite, input, contador de frame. Imprime hashes para comparacao externa.
 *
 * Nao usa display, GPU nem emulador: roda em CI headless por construcao.
 * Norma: docs/specs/conformance.md (nivel 1) e docs/specs/abi-probe.md (formato de saida)
 */
#include "../ral/ral.h"

#include <stdio.h>
#include <string.h>

#define MAP_ENTRIES (MECHA_HOST_SOFT_MAP_COLS * MECHA_HOST_SOFT_MAP_ROWS)
#define FRAMES 120

static void fill_tile(uint8_t *tile)
{
  for (uint32_t index = 0U; index < MECHA_HOST_SOFT_TILE_BYTES; index++) {
    /* Padrao com buracos (indice 0 e transparente) para exercitar a composicao. */
    tile[index] = (uint8_t)((index % 7U) == 0U ? 0U : (1U + (index % 3U)));
  }
}

int main(void)
{
  mecha_boot_config config;
  uint8_t tile[MECHA_HOST_SOFT_TILE_BYTES];
  uint16_t map[MAP_ENTRIES];
  mecha_rgb8 colors[4];
  mecha_sprite_cmd sprite;
  uint32_t pressed_events = 0U;
  uint32_t hash_frame_0 = 0U;
  uint32_t hash_frame_60 = 0U;

  mecha_host_soft_boot(&config);
  mecha_ral.init(&config);

  fill_tile(tile);

  for (uint32_t index = 0U; index < MAP_ENTRIES; index++) {
    /* Variedade deterministica de tiles e flags, incluindo flip. */
    uint16_t entry = (uint16_t)(index % 3U);
    if ((index % 17U) == 0U) {
      entry = (uint16_t)(entry | 0x4000U); /* hflip */
    }
    map[index] = entry;
  }

  colors[0] = (mecha_rgb8){ 0U, 0U, 0U, 0U };
  colors[1] = (mecha_rgb8){ 255U, 40U, 40U, 255U };
  colors[2] = (mecha_rgb8){ 40U, 220U, 80U, 255U };
  colors[3] = (mecha_rgb8){ 60U, 90U, 255U, 255U };

  mecha_ral.video_upload_tiles(0U, tile, (uint32_t)sizeof tile);
  mecha_ral.video_set_palette(0U, colors, (uint16_t)(sizeof colors / sizeof colors[0]));
  mecha_ral.video_upload_map(0U, map, (uint16_t)MAP_ENTRIES);

  (void)memset(&sprite, 0, sizeof sprite);
  sprite.size_tiles.width_px = 16;
  sprite.size_tiles.height_px = 16;
  sprite.tileset.first_tile = 0U;
  sprite.palette = 0U;
  sprite.priority = 1U;

  for (uint32_t frame = 0U; frame < FRAMES; frame++) {
    mecha_input_state input;

    mecha_ral.video_begin_frame();
    mecha_ral.video_set_plane_scroll(0U, (int16_t)(frame * 2U), (int16_t)(frame % 64U));

    mecha_ral.video_clear_sprites();
    sprite.x_px = (int16_t)(20 + (frame % 200U));
    sprite.y_px = (int16_t)(30 + (frame % 120U));
    sprite.flip_h = (frame % 8U) >= 4U;
    mecha_ral.video_draw_sprite(&sprite);

    mecha_ral.video_end_frame();

    mecha_ral.input_poll(&input);
    pressed_events += (uint32_t)input.buttons_pressed;

    if (frame == 0U) {
      hash_frame_0 = mecha_host_soft_framebuffer_hash();
    }
    if (frame == 60U) {
      hash_frame_60 = mecha_host_soft_framebuffer_hash();
    }

    mecha_ral.video_wait_vblank();
  }

  (void)printf("frames=%u\n", (unsigned)mecha_ral.time_frame_count());
  (void)printf("hash_frame_0=%08x\n", (unsigned)hash_frame_0);
  (void)printf("hash_frame_60=%08x\n", (unsigned)hash_frame_60);
  (void)printf("hash_final=%08x\n", (unsigned)mecha_host_soft_framebuffer_hash());
  (void)printf("pressed_events=%u\n", (unsigned)pressed_events);

  mecha_ral.shutdown();
  return 0;
}
