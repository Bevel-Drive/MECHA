/* SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0 */
/* MECHA — alvo host_soft: API extra da RAL para drivers de teste.
 *
 * Nao faz parte de mecha_ral.h: o core nunca ve isto. Existe para que o binario de
 * conformidade consiga ler o framebuffer e calcular hash sem depender de display.
 */
#ifndef MECHA_HOST_SOFT_RAL_H
#define MECHA_HOST_SOFT_RAL_H

#include <mecha/mecha_ral.h>
#include <stdint.h>

#define MECHA_HOST_SOFT_WIDTH 320
#define MECHA_HOST_SOFT_HEIGHT 240
#define MECHA_HOST_SOFT_MAP_COLS 64
#define MECHA_HOST_SOFT_MAP_ROWS 32
#define MECHA_HOST_SOFT_TILES 1024
#define MECHA_HOST_SOFT_TILE_BYTES 64
#define MECHA_HOST_SOFT_SPRITES 256

/* Framebuffer composto pelo ultimo video_end_frame: indices de paleta, 8bpp. */
const uint8_t *mecha_host_soft_framebuffer(void);

/* FNV-1a 32 do framebuffer inteiro. Estavel entre execucoes identicas. */
uint32_t mecha_host_soft_framebuffer_hash(void);

/* Preenche `config` com valores deterministicos usados pelo binario de conformidade. */
void mecha_host_soft_boot(mecha_boot_config *config);

#endif /* MECHA_HOST_SOFT_RAL_H */
