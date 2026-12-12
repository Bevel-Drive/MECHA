/* SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0 */
/* MECHA — driver de host para o jogo de referencia.
 *
 * Este arquivo e o UNICO com stdio: o jogo (bounce.c) e freestanding. A separacao e o
 * que permite compilar o mesmo jogo para GBA/Genesis sem tocar nele.
 */
#include "../ral/ral.h"
#include "bounce.h"

#include <mecha/core.h>

#include <stdio.h>

#define FRAMES 180U

int main(void)
{
  mecha_boot_config config;

  mecha_host_soft_boot(&config);
  mecha_core_init(&config);
  bounce_init();

  for (uint32_t frame = 0U; frame < FRAMES; frame++) {
    mecha_input_state input;
    mecha_core_input_poll(&input);
    mecha_core_begin_frame();
    bounce_frame(&input);
    mecha_core_end_frame();
  }

  (void)printf("frames=%u\n", (unsigned)mecha_core_frame_count());
  (void)printf("hash_final=%08x\n", (unsigned)mecha_host_soft_framebuffer_hash());
  (void)printf("player_x=%d\n", (int)bounce_player_x());
  (void)printf("player_y=%d\n", (int)bounce_player_y());
  (void)printf("scroll_x=%d\n", (int)bounce_scroll_x());

  mecha_core_shutdown();
  return 0;
}
