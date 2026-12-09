/* SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0 */
/* MECHA — sonda de ABI, unidade de traducao separada.
 *
 * Existe para provar que o ABI de chamada atravessa fronteira de TU: se o
 * compilador passasse struct por valor de forma diferente entre arquivos, a
 * soma voltaria errada. Ver docs/specs/abi-probe.md §3.3.
 */
#include "mecha_abi_probe.h"

int32_t mecha_abi_probe_sum_triple(struct mecha_probe_triple value)
{
  return (int32_t)value.a + (int32_t)value.b + (int32_t)value.c;
}
