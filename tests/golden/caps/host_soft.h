/* SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0 */
/* MECHA — mecha_caps.h GERADO. NAO EDITE.
 *
 * Gerador:   src/build/emit/caps.zig
 * Alvo:      mecha.host_soft
 * Entrada:   targets/host_soft/mecha.ads
 *            targets/host_soft/mecha.gds
 * caps_hash: 37ec19a729e7f9c1
 *
 * Fonte de verdade: o par .ads/.gds e src/build/model.zig. Se este arquivo estiver
 * errado, o bug esta no gerador — nunca aqui (AGENTS.md §11).
 */
#ifndef MECHA_CAPS_H
#define MECHA_CAPS_H


/* --- Identidade --- */
#define MECHA_TARGET_ID "mecha.host_soft"
#define MECHA_CAPS_HASH "37ec19a729e7f9c1"

/* --- ABI (docs/specs/abi-spec.md §2) --- */
/* MSL R1: char de 8 bits e pre-requisito de alvo, nao uma derivacao. */
#define MECHA_ABI_CHAR_BIT 8
#define MECHA_ABI_SIZE_T_BITS 32 /* maior regiao: 0x40000000 bytes (MSL R4) */
#define MECHA_ABI_PTR_BITS 64 /* address_bus_bits: 48 */
#define MECHA_ABI_MAX_ALIGN 16
#define MECHA_ABI_STACK_ALIGN 16
#define MECHA_ABI_ENDIAN_LITTLE 1
#define MECHA_ABI_HAS_FPU_IEEE754 1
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
#define MECHA_VIDEO_WIDTH_PX 320
#define MECHA_VIDEO_HEIGHT_PX 240
#define MECHA_VIDEO_SCANLINES 240
#define MECHA_VIDEO_REFRESH_HZ_X100 6000
#define MECHA_VIDEO_PALETTE_ENTRIES 256
#define MECHA_VIDEO_SPRITES_PER_LINE 240
#define MECHA_VIDEO_SPRITES_PER_FRAME 256

/* --- Memoria --- */
#define MECHA_MEMORY_WORK_RAM_BYTES 0x40000000
#define MECHA_MEMORY_SAVE_RAM_BYTES 0x0

/* --- Planos e slots de VRAM (do .gds) --- */
#define MECHA_PLANE_BACKGROUND_A 0
#define MECHA_PLANE_BACKGROUND_B 1
#define MECHA_VRAM_SLOT_TILE_AREA 0
#define MECHA_VRAM_SLOT_PALETTE 1
#define MECHA_VRAM_SLOT_MAP_A 2
#define MECHA_VRAM_SLOT_MAP_B 3

/* --- Capabilities (vocabulario fechado: src/build/capabilities.zig) --- */
#define MECHA_HAS_VIDEO_TILE_PLANES(n) ((n) <= 2)
#define MECHA_HAS_VIDEO_SPRITES_PER_LINE(n) ((n) <= 240)
#define MECHA_HAS_VIDEO_SPRITES_PER_FRAME(n) ((n) <= 256)
#define MECHA_HAS_VIDEO_PALETTE_ENTRIES(n) ((n) <= 256)
#define MECHA_HAS_VIDEO_HSCROLL_PER_SCANLINE (1)
#define MECHA_HAS_VIDEO_VSCROLL_PER_SCANLINE (0)
#define MECHA_HAS_VIDEO_WINDOW (0)
#define MECHA_HAS_VIDEO_SHADOW_HIGHLIGHT (0)
#define MECHA_HAS_VIDEO_PRIORITY_BLEND (0)
#define MECHA_HAS_VIDEO_INTERLACE (0)
#define MECHA_HAS_VIDEO_MOSAIC (0)
#define MECHA_HAS_VIDEO_COLOR_MATH_ADD (0)
#define MECHA_HAS_VIDEO_COLOR_MATH_SUB (0)
#define MECHA_HAS_VIDEO_ROTATION_SCALING (0)
#define MECHA_HAS_VIDEO_ALPHA_BLEND (0)
#define MECHA_HAS_VIDEO_PERSPECTIVE_CORRECTION (0)
#define MECHA_HAS_VIDEO_FOG (0)
#define MECHA_HAS_VIDEO_Z_BUFFER (0)
#define MECHA_HAS_VIDEO_PALETTE_SWAP_PER_FRAME (0)
#define MECHA_HAS_AUDIO_PSG (0)
#define MECHA_HAS_AUDIO_YM2612 (0)
#define MECHA_HAS_AUDIO_ADPCM (0)
#define MECHA_HAS_INPUT_GAMEPAD_3BTN (0)
#define MECHA_HAS_INPUT_GAMEPAD_6BTN (0)
#define MECHA_HAS_RUNTIME_VBLANK_IRQ (0)
#define MECHA_HAS_RUNTIME_HBLANK_IRQ (0)
#define MECHA_HAS_RUNTIME_DMA (0)
#define MECHA_HAS_RUNTIME_DETERMINISTIC_TIMING (0)
#define MECHA_HAS_RUNTIME_LUA_SCRIPTING (0)
#define MECHA_HAS_RUNTIME_DEBUG_OVERLAY (0)
#define MECHA_HAS_STORAGE_SRAM ((0) > 0)
#define MECHA_HAS_MATH_FAST_DIV (0)

#endif /* MECHA_CAPS_H */
