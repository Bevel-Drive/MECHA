/* SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0 */
/* MECHA — API portatil de tiles: despacho fino para a RAL.
 *
 * Nao ha logica aqui de proposito: toda decisao de hardware e do alvo, e toda
 * decisao de jogo e do jogo. A camada existe para que o jogo nao veja mecha_ral. */
#include <mecha/tile.h>

mecha_tileset_handle mecha_tile_tileset_load(mecha_vram_slot slot, const void *tiles,
                                             uint32_t byte_count, uint16_t first_tile,
                                             uint16_t tile_count)
{
  mecha_tileset_handle handle;

  mecha_ral.video_upload_tiles(slot, tiles, byte_count);
  handle.slot = slot;
  handle.first_tile = first_tile;
  handle.tile_count = tile_count;
  return handle;
}

void mecha_tile_palette_set(mecha_vram_slot slot, const mecha_rgb8 *colors,
                            uint16_t color_count)
{
  mecha_ral.video_set_palette(slot, colors, color_count);
}

void mecha_tile_map_load(mecha_plane_id plane, const uint16_t *entries,
                         uint16_t entry_count)
{
  mecha_ral.video_upload_map(plane, entries, entry_count);
}

void mecha_tile_plane_set_scroll(mecha_plane_id plane, int16_t x_px, int16_t y_px)
{
  mecha_ral.video_set_plane_scroll(plane, x_px, y_px);
}

void mecha_tile_sprite_clear(void)
{
  mecha_ral.video_clear_sprites();
}

void mecha_tile_sprite_draw(const mecha_sprite_cmd *command)
{
  mecha_ral.video_draw_sprite(command);
}
