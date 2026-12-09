/* SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0 */
/* MECHA — sonda de ABI, parte portatil. Ver docs/specs/abi-probe.md */
#include "mecha_abi_probe.h"

/* mecha_sprite_cmd e mecha_input_state vem do contrato da RAL. A sonda mede o
 * layout deles para provar que a MSL R7/R8 valeu. */
#include <mecha/mecha_ral.h>

#include <stddef.h>

uint32_t mecha_abi_probe_hash(const char *text)
{
  uint32_t hash = 2166136261UL;
  const char *cursor = text;

  while (*cursor != '\0') {
    hash ^= (uint32_t)(uint8_t)*cursor;
    hash *= 16777619UL;
    cursor++;
  }
  return hash;
}

void mecha_abi_probe_fill(struct mecha_abi_report *report)
{
  const struct mecha_probe_triple triple = { 1, 2, 3 };
  uint8_t *bytes = (uint8_t *)report;
  uint32_t checksum = 0UL;
  uint16_t index;

  report->magic = MECHA_ABI_PROBE_MAGIC;
  report->report_version = (uint16_t)MECHA_ABI_PROBE_VERSION;
  report->probe_flags = 0U;
  report->target_id_hash = mecha_abi_probe_hash(MECHA_TARGET_ID);

  report->char_bits = (uint8_t)(sizeof(char) * 8U);
  report->short_bytes = (uint8_t)sizeof(short);
  report->int_bytes = (uint8_t)sizeof(int);
  report->long_bytes = (uint8_t)sizeof(long);
  report->long_long_bytes = (uint8_t)sizeof(long long);
  report->ptr_bytes = (uint8_t)sizeof(void *);
  report->size_t_bytes = (uint8_t)sizeof(size_t);
  report->mecha_size_t_bytes = (uint8_t)sizeof(mecha_size_t);
  report->max_align = (uint8_t)MECHA_ABI_MAX_ALIGN;
  report->fn_ptr_bytes = (uint8_t)sizeof(void (*)(void));
  report->has_fpu = (uint8_t)(MECHA_ABI_HAS_FPU_IEEE754 ? 1 : 0);

  /* Endianness medida, nao declarada: 0x0102 em memoria. */
  {
    volatile uint16_t probe_word = 0x0102U;
    const uint8_t *probe_bytes = (const uint8_t *)&probe_word;
    report->endian_little = (uint8_t)(probe_bytes[0] == 0x02U ? 1 : 0);
  }

  report->sizeof_sprite_cmd = (uint16_t)sizeof(mecha_sprite_cmd);
  report->offsetof_sprite_cmd_priority =
      (uint16_t)offsetof(mecha_sprite_cmd, priority);
  report->sizeof_probe_vec2 = (uint16_t)sizeof(struct mecha_probe_vec2);
  report->offsetof_probe_vec2_y = (uint16_t)offsetof(struct mecha_probe_vec2, y);

  report->by_value_call_result = (uint32_t)mecha_abi_probe_sum_triple(triple);

  for (index = 0U; index < (uint16_t)(MECHA_ABI_PROBE_BYTES - 4U); index++) {
    checksum += (uint32_t)bytes[index];
  }
  report->checksum = checksum;
}

bool mecha_abi_probe_is_valid(const struct mecha_abi_report *report)
{
  const uint8_t *bytes = (const uint8_t *)report;
  uint32_t checksum = 0UL;
  uint16_t index;

  if (report->magic != MECHA_ABI_PROBE_MAGIC) {
    return false;
  }
  if (report->report_version != (uint16_t)MECHA_ABI_PROBE_VERSION) {
    return false;
  }
  for (index = 0U; index < (uint16_t)(MECHA_ABI_PROBE_BYTES - 4U); index++) {
    checksum += (uint32_t)bytes[index];
  }
  return checksum == report->checksum;
}
