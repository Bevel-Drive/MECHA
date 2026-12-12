/* SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0 */
/* MECHA — nucleo portatil. Sem stdio, sem malloc, sem plataforma. */
#include <mecha/core.h>

static uint32_t mecha_core_frames;
static bool mecha_core_running;

void mecha_core_init(const mecha_boot_config *config)
{
  mecha_ral.init(config);
  mecha_core_frames = 0U;
  mecha_core_running = true;
}

void mecha_core_shutdown(void)
{
  if (!mecha_core_running) {
    return;
  }
  mecha_ral.shutdown();
  mecha_core_running = false;
}

void mecha_core_begin_frame(void)
{
  mecha_ral.video_begin_frame();
}

void mecha_core_end_frame(void)
{
  mecha_ral.video_end_frame();
  mecha_ral.video_wait_vblank();
  mecha_core_frames++;
}

uint32_t mecha_core_frame_count(void)
{
  return mecha_core_frames;
}

bool mecha_core_is_running(void)
{
  return mecha_core_running;
}

void mecha_core_request_quit(void)
{
  mecha_core_running = false;
}

void mecha_core_input_poll(mecha_input_state *out_state)
{
  if (out_state == NULL) {
    return;
  }
  mecha_ral.input_poll(out_state);
}
