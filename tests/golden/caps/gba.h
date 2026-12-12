/* SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0 */
/* MECHA — mecha_caps.h GERADO. NAO EDITE.
 *
 * Gerador:   src/build/emit/caps.zig
 * Alvo:      nintendo.gba
 * Entrada:   targets/gba/mecha.ads
 *            targets/gba/mecha.gds
 * caps_hash: 4edcaa6353ba4315
 *
 * Fonte de verdade: o par .ads/.gds e src/build/model.zig. Se este arquivo estiver
 * errado, o bug esta no gerador — nunca aqui (AGENTS.md §11).
 */
#ifndef MECHA_CAPS_H
#define MECHA_CAPS_H


/* --- Identidade --- */
#define MECHA_TARGET_ID "nintendo.gba"
#define MECHA_CAPS_HASH "4edcaa6353ba4315"

/* --- ABI (docs/specs/abi-spec.md §2) --- */
/* MSL R1: char de 8 bits e pre-requisito de alvo, nao uma derivacao. */
#define MECHA_ABI_CHAR_BIT 8
#define MECHA_ABI_SIZE_T_BITS 32 /* maior regiao: 0x2000000 bytes (MSL R4) */
#define MECHA_ABI_PTR_BITS 32 /* address_bus_bits: 32 */
#define MECHA_ABI_MAX_ALIGN 4
#define MECHA_ABI_STACK_ALIGN 4
#define MECHA_ABI_ENDIAN_LITTLE 1
#define MECHA_ABI_HAS_FPU_IEEE754 0
#define MECHA_ABI_HAS_INT64 1
#define MECHA_ABI_HAS_HEAP 1
#define MECHA_ABI_FUNCTION_POINTER_IS_DATA_POINTER 1
#define MECHA_ABI_SUPPORTS_VARARGS 1

/* --- Pipeline grafico --- */
#define MECHA_PIPELINE_TILE_SPRITE_SCANLINE 0
#define MECHA_PIPELINE_FRAMEBUFFER_CHUNKY 1
#define MECHA_PIPELINE_RASTERIZER_FIXED 2
#define MECHA_PIPELINE_RASTERIZER_PROGRAMMABLE 3
#define MECHA_PIPELINE_MODEL MECHA_PIPELINE_TILE_SPRITE_SCANLINE
#define MECHA_HAS_TILE_PIPELINE (1)

/* --- Video --- */
#define MECHA_VIDEO_WIDTH_PX 240
#define MECHA_VIDEO_HEIGHT_PX 160
#define MECHA_VIDEO_SCANLINES 228
#define MECHA_VIDEO_REFRESH_HZ_X100 5973
#define MECHA_VIDEO_PALETTE_ENTRIES 512
#define MECHA_VIDEO_SPRITES_PER_LINE 128
#define MECHA_VIDEO_SPRITES_PER_FRAME 128

/* --- Memoria --- */
#define MECHA_MEMORY_WORK_RAM_BYTES 0x40000
#define MECHA_MEMORY_SAVE_RAM_BYTES 0x8000

/* --- Planos e slots de VRAM (do .gds) --- */
#define MECHA_PLANE_BACKGROUND_0 0
#define MECHA_PLANE_BACKGROUND_1 1
#define MECHA_PLANE_BACKGROUND_2 2
#define MECHA_PLANE_BACKGROUND_3 3
#define MECHA_VRAM_SLOT_TILE_AREA_4BPP 0
#define MECHA_VRAM_SLOT_BITMAP_MODE_3 1
#define MECHA_VRAM_SLOT_BITMAP_MODE_4 2
#define MECHA_VRAM_SLOT_BITMAP_MODE_5 3

/* --- Capabilities (vocabulario fechado: src/build/capabilities.zig) --- */
#define MECHA_HAS_VIDEO_TILE_PLANES(n) ((n) <= 4)
#define MECHA_HAS_VIDEO_SPRITES_PER_LINE(n) ((n) <= 128)
#define MECHA_HAS_VIDEO_SPRITES_PER_FRAME(n) ((n) <= 128)
#define MECHA_HAS_VIDEO_PALETTE_ENTRIES(n) ((n) <= 512)
#define MECHA_HAS_VIDEO_HSCROLL_PER_SCANLINE (1)
#define MECHA_HAS_VIDEO_VSCROLL_PER_SCANLINE (0)
#define MECHA_HAS_VIDEO_WINDOW (0)
#define MECHA_HAS_VIDEO_SHADOW_HIGHLIGHT (0)
#define MECHA_HAS_VIDEO_PRIORITY_BLEND (0)
#define MECHA_HAS_VIDEO_INTERLACE (1)
#define MECHA_HAS_VIDEO_MOSAIC (1)
#define MECHA_HAS_VIDEO_COLOR_MATH_ADD (1)
#define MECHA_HAS_VIDEO_COLOR_MATH_SUB (1)
#define MECHA_HAS_VIDEO_ROTATION_SCALING (1)
#define MECHA_HAS_VIDEO_ALPHA_BLEND (1)
#define MECHA_HAS_VIDEO_PERSPECTIVE_CORRECTION (0)
#define MECHA_HAS_VIDEO_FOG (0)
#define MECHA_HAS_VIDEO_Z_BUFFER (0)
#define MECHA_HAS_VIDEO_PALETTE_SWAP_PER_FRAME (0)
#define MECHA_HAS_AUDIO_PSG (0)
#define MECHA_HAS_AUDIO_YM2612 (0)
#define MECHA_HAS_AUDIO_ADPCM (0)
#define MECHA_HAS_INPUT_GAMEPAD_3BTN (0)
#define MECHA_HAS_INPUT_GAMEPAD_6BTN (0)
#define MECHA_HAS_RUNTIME_VBLANK_IRQ (1)
#define MECHA_HAS_RUNTIME_HBLANK_IRQ (1)
#define MECHA_HAS_RUNTIME_DMA (1)
#define MECHA_HAS_RUNTIME_DETERMINISTIC_TIMING (0)
#define MECHA_HAS_RUNTIME_LUA_SCRIPTING (0)
#define MECHA_HAS_RUNTIME_DEBUG_OVERLAY (0)
#define MECHA_HAS_STORAGE_SRAM ((32768) > 0)
#define MECHA_HAS_MATH_FAST_DIV (0)

#endif /* MECHA_CAPS_H */
