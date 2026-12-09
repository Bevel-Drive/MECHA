/* SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0 */
/* MECHA — sonda de ABI (mecha.abi/1). Parte portatil: preenche o relatorio.
 *
 * Norma: docs/specs/abi-probe.md
 * Transporte (para onde o relatorio vai) e responsabilidade de cada alvo:
 *   host    -> arquivo binario
 *   genesis -> SRAM (dump .srm pelo emulador)
 *
 * Este arquivo compila em QUALQUER alvo sem #ifdef: todas as diferencas vem
 * de mecha_caps.h.
 */
#ifndef MECHA_ABI_PROBE_H
#define MECHA_ABI_PROBE_H

#include <mecha/mecha_abi.h>

#ifdef __cplusplus
extern "C" {
#endif

#define MECHA_ABI_PROBE_MAGIC   0x4D454348UL /* "MECH" */
#define MECHA_ABI_PROBE_VERSION 1
#define MECHA_ABI_PROBE_BYTES   40

/* Relatorio. Tamanho fixo e verificado; todo campo e uintN_t (MSL R3). */
struct mecha_abi_report {
  uint32_t magic;
  uint16_t report_version;
  uint16_t probe_flags;
  uint32_t target_id_hash;   /* FNV-1a de MECHA_TARGET_ID */

  uint8_t  char_bits;
  uint8_t  short_bytes;
  uint8_t  int_bytes;
  uint8_t  long_bytes;
  uint8_t  long_long_bytes;
  uint8_t  ptr_bytes;
  uint8_t  size_t_bytes;
  uint8_t  mecha_size_t_bytes;
  uint8_t  max_align;
  uint8_t  fn_ptr_bytes;
  uint8_t  endian_little;
  uint8_t  has_fpu;

  uint16_t sizeof_sprite_cmd;
  uint16_t offsetof_sprite_cmd_priority;
  uint16_t sizeof_probe_vec2;
  uint16_t offsetof_probe_vec2_y;

  uint32_t by_value_call_result; /* soma esperada: 6 (1+2+3) */
  uint32_t checksum;             /* soma modulo 2^32 dos bytes anteriores */
};

MECHA_ABI_STATIC_ASSERT(sizeof(struct mecha_abi_report) == MECHA_ABI_PROBE_BYTES,
                        probe_report_is_40_bytes);

/* Struct pequena usada para provar layout e passagem por valor (MSL R7/R8). */
struct mecha_probe_vec2 {
  int16_t x;
  int16_t y;
};

struct mecha_probe_triple {
  int16_t a;
  int16_t b;
  int16_t c;
};

/* Definida em mecha_abi_probe_extern.c: TU separada, para provar que o ABI de
 * chamada atravessa fronteira de unidade de traducao. */
int32_t mecha_abi_probe_sum_triple(struct mecha_probe_triple value);

/* Preenche o relatorio. Nao aloca, nao escreve fora de `report`. */
void mecha_abi_probe_fill(struct mecha_abi_report *report);

/* true se magic, versao e checksum conferem. */
bool mecha_abi_probe_is_valid(const struct mecha_abi_report *report);

/* FNV-1a 32 bits sobre uma string. */
uint32_t mecha_abi_probe_hash(const char *text);

#ifdef __cplusplus
}
#endif

#endif /* MECHA_ABI_PROBE_H */
