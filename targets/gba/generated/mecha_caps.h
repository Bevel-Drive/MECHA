/* SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0 */
/* MECHA — mecha_caps.h GERADO. NAO EDITE.
 *
 * Gerador: src/build/generator.zig
 * Entrada: targets/gba/mecha.ads + targets/gba/mecha.gds
 *
 * Exemplo de saida para um alvo de 32 bits, little-endian, tile/sprite.
 */
#ifndef MECHA_CAPS_H
#define MECHA_CAPS_H

#define MECHA_TARGET_ID "nintendo.gba"
#define MECHA_CAPS_SCHEMA_ADS "mecha.ads/1"
#define MECHA_CAPS_SCHEMA_GDS "mecha.gds/1"

/* --- ABI (docs/specs/abi-spec.md §2) --- */
#define MECHA_ABI_CHAR_BIT              8
#define MECHA_ABI_SIZE_T_BITS           32
#define MECHA_ABI_PTR_BITS              32
#define MECHA_ABI_MAX_ALIGN             4
#define MECHA_ABI_STACK_ALIGN           4
#define MECHA_ABI_ENDIAN_LITTLE         1
#define MECHA_ABI_HAS_FPU_IEEE754       0
#define MECHA_ABI_HAS_INT64             1
#define MECHA_ABI_HAS_HEAP              1
#define MECHA_ABI_FUNCTION_POINTER_IS_DATA_POINTER 1
#define MECHA_ABI_SUPPORTS_VARARGS      1

/* --- Video (do .gds) --- */
#define MECHA_PIPELINE_TILE_SPRITE_SCANLINE    0
#define MECHA_PIPELINE_FRAMEBUFFER_CHUNKY      1
#define MECHA_PIPELINE_RASTERIZER_FIXED        2
#define MECHA_PIPELINE_RASTERIZER_PROGRAMMABLE 3

#define MECHA_PIPELINE_MODEL MECHA_PIPELINE_TILE_SPRITE_SCANLINE
#define MECHA_VIDEO_WIDTH_PX            240
#define MECHA_VIDEO_HEIGHT_PX           160
#define MECHA_VIDEO_SCANLINES           228
#define MECHA_VIDEO_REFRESH_HZ_X100     5973
#define MECHA_VIDEO_PALETTE_ENTRIES     512
#define MECHA_VIDEO_SPRITES_PER_LINE    128
#define MECHA_VIDEO_SPRITES_PER_FRAME   128

#define MECHA_HAS_VIDEO_TILE_PLANES(plane_count)       ((plane_count) <= 4)
#define MECHA_HAS_VIDEO_SPRITES_PER_LINE(sprite_count) ((sprite_count) <= 128)
#define MECHA_HAS_VIDEO_PALETTE_ENTRIES(entry_count)   ((entry_count) <= 512)
#define MECHA_HAS_VIDEO_HSCROLL_PER_LINE               (1)
#define MECHA_HAS_VIDEO_ROTATION_SCALING               (1)
#define MECHA_HAS_VIDEO_ALPHA_BLEND                    (1)

/* --- Memoria (do .ads) --- */
#define MECHA_MEMORY_WORK_RAM_BYTES     0x40000UL
#define MECHA_MEMORY_SAVE_RAM_BYTES     0x8000UL

/* --- Runtime (do .ads ral.provides_capabilities) --- */
#define MECHA_HAS_VBLANK_IRQ            1
#define MECHA_HAS_HBLANK_IRQ            1
#define MECHA_HAS_DMA                   1
#define MECHA_HAS_SCRIPTING_LUA         0
#define MECHA_HAS_DEBUG_OVERLAY         0

#endif /* MECHA_CAPS_H */
