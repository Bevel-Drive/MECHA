/* SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0 */
/* MECHA — API portatil: video por tiles (pipeline tile_sprite_scanline).
 *
 * Norma: docs/specs/portable-api.md §4
 *
 * Este header so existe em alvos cujo .gds declara pipeline_model
 * tile_sprite_scanline. O build recusa o contrario (ADR 0006).
 *
 * Identificadores de plano e slot vem do .gds, gerados em mecha_caps.h:
 *   MECHA_PLANE_<ID>       ex.: MECHA_PLANE_BACKGROUND_A
 *   MECHA_VRAM_SLOT_<ID>   ex.: MECHA_VRAM_SLOT_TILE_AREA
 * O jogo nunca usa indice numerico.
 *
 * LIMITE CONHECIDO: as entradas de mapa desta API tem 16 bits, que e o
 * `planes[].entry_bits` de todos os alvos atuais. Alvo com entry_bits != 16 exige
 * uma variante desta API — registrado em docs/issues-backlog.md.
 */
#ifndef MECHA_TILE_H
#define MECHA_TILE_H

#include <mecha/core.h>

#ifdef __cplusplus
extern "C" {
#endif

#if !MECHA_HAS_TILE_PIPELINE
#error "mecha/tile.h exige pipeline_model tile_sprite_scanline (ver mecha.gds)"
#endif

/* Sobe os tiles para o slot e devolve o handle logico. Nao aloca. */
mecha_tileset_handle mecha_tile_tileset_load(mecha_vram_slot slot, const void *tiles,
                                             uint32_t byte_count, uint16_t first_tile,
                                             uint16_t tile_count);

void mecha_tile_palette_set(mecha_vram_slot slot, const mecha_rgb8 *colors,
                            uint16_t color_count);

void mecha_tile_map_load(mecha_plane_id plane, const uint16_t *entries,
                         uint16_t entry_count);

void mecha_tile_plane_set_scroll(mecha_plane_id plane, int16_t x_px, int16_t y_px);

void mecha_tile_sprite_clear(void);
void mecha_tile_sprite_draw(const mecha_sprite_cmd *command);

#ifdef __cplusplus
}
#endif

#endif /* MECHA_TILE_H */
