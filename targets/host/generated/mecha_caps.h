/* SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0 */
/* MECHA — mecha_caps.h GERADO. NAO EDITE.
 *
 * Gerador: src/build/generator.zig
 * Entrada: targets/host/mecha.ads + targets/host/mecha.gds
 * Hasta deste arquivo: sha256 do par (.ads,.gds) — ver build/host/caps.sha256
 *
 * Este e um exemplo de saida real do gerador, versionado apenas enquanto
 * o gerador nao existe. A partir da Fase 0 ele passa a build/<target>/generated/.
 */
#ifndef MECHA_CAPS_H
#define MECHA_CAPS_H

#define MECHA_TARGET_ID "mecha.host"
#define MECHA_CAPS_SCHEMA_ADS "mecha.ads/1"
#define MECHA_CAPS_SCHEMA_GDS "mecha.gds/1"

/* --- ABI (docs/specs/abi-spec.md §2) --- */
#define MECHA_ABI_CHAR_BIT              8
#define MECHA_ABI_SIZE_T_BITS           32
#define MECHA_ABI_PTR_BITS              64
#define MECHA_ABI_MAX_ALIGN             16
#define MECHA_ABI_STACK_ALIGN           16
#define MECHA_ABI_ENDIAN_LITTLE         1
#define MECHA_ABI_HAS_FPU_IEEE754       1
#define MECHA_ABI_HAS_INT64             1
#define MECHA_ABI_HAS_HEAP              1
#define MECHA_ABI_FUNCTION_POINTER_IS_DATA_POINTER 1
#define MECHA_ABI_SUPPORTS_VARARGS      1

/* --- Video (do .gds) --- */
#define MECHA_PIPELINE_TILE_SPRITE_SCANLINE    0
#define MECHA_PIPELINE_FRAMEBUFFER_CHUNKY      1
#define MECHA_PIPELINE_RASTERIZER_FIXED        2
#define MECHA_PIPELINE_RASTERIZER_PROGRAMMABLE 3

#define MECHA_PIPELINE_MODEL MECHA_PIPELINE_RASTERIZER_PROGRAMMABLE
#define MECHA_VIDEO_WIDTH_PX            960
#define MECHA_VIDEO_HEIGHT_PX           540
#define MECHA_VIDEO_SCANLINES           540
#define MECHA_VIDEO_REFRESH_HZ_X100     6000
#define MECHA_VIDEO_PALETTE_ENTRIES     0
#define MECHA_VIDEO_SPRITES_PER_LINE    0
#define MECHA_VIDEO_SPRITES_PER_FRAME   0

#define MECHA_HAS_VIDEO_TILE_PLANES(plane_count)      (0)
#define MECHA_HAS_VIDEO_SPRITES_PER_LINE(sprite_count) (0)
#define MECHA_HAS_VIDEO_PALETTE_ENTRIES(entry_count)   (0)
#define MECHA_HAS_VIDEO_HSCROLL_PER_LINE               (1)
#define MECHA_HAS_VIDEO_ROTATION_SCALING               (1)
#define MECHA_HAS_VIDEO_ALPHA_BLEND                    (1)

/* --- Memoria (do .ads) --- */
#define MECHA_MEMORY_WORK_RAM_BYTES     0x400000000ULL
#define MECHA_MEMORY_SAVE_RAM_BYTES     0

/* --- Runtime (do .ads ral.provides_capabilities) --- */
#define MECHA_HAS_VBLANK_IRQ            1
#define MECHA_HAS_HBLANK_IRQ            0
#define MECHA_HAS_DMA                   0
#define MECHA_HAS_SCRIPTING_LUA         1
#define MECHA_HAS_DEBUG_OVERLAY         1

#endif /* MECHA_CAPS_H */
