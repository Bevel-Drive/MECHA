/* SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0 */
/* MECHA — jogo de referencia: sprite quicando sobre um mapa de tiles.
 *
 * Escrito apenas com mecha/core.h e mecha/tile.h: nada de stdio, nada de plataforma.
 * Este arquivo compila tanto no host quanto em alvo freestanding. */
#ifndef BOUNCE_H
#define BOUNCE_H

#include <mecha/core.h>

void bounce_init(void);
void bounce_frame(const mecha_input_state *input);

int16_t bounce_player_x(void);
int16_t bounce_player_y(void);
int16_t bounce_scroll_x(void);

#endif /* BOUNCE_H */
