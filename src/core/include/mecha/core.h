/* SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0 */
/* MECHA — API portatil: nucleo.
 *
 * Norma: docs/specs/portable-api.md §2-§3
 *
 * Regras (nao negociaveis):
 *  - nada de plataforma aqui: so mecha_ral_* via mecha_ral_t (ADR 0002/0003);
 *  - ciclo de vida explicito: init -> [begin/end frame] -> shutdown;
 *  - nenhuma funcao bloqueia; `mecha_core_end_frame` sincroniza com o vblank.
 */
#ifndef MECHA_CORE_H
#define MECHA_CORE_H

#include <mecha/mecha_abi.h>
#include <mecha/mecha_ral.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Idempotente. Falha de boot e fatal (`mecha_ral_fatal`), nunca retorna erro. */
void mecha_core_init(const mecha_boot_config *config);

void mecha_core_shutdown(void);

/* Delimitam um frame logico. `end_frame` apresenta e espera o vblank. */
void mecha_core_begin_frame(void);
void mecha_core_end_frame(void);

/* Frames logicos desde o init. Nunca deriva de relogio de parede. */
uint32_t mecha_core_frame_count(void);

bool mecha_core_is_running(void);
void mecha_core_request_quit(void);

/* Estado normalizado de input: ausencia de botao e 0, nunca -1. */
void mecha_core_input_poll(mecha_input_state *out_state);

#ifdef __cplusplus
}
#endif

#endif /* MECHA_CORE_H */
