/* SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0 */
/* MECHA — sonda de ABI, transporte do alvo host.
 *
 * Escreve build/host/conform/abi_report.bin e imprime um resumo legivel.
 * Uso: abi_probe_host <caminho-de-saida>
 */
#include "mecha_abi_probe.h"

#include <stdio.h>
#include <string.h>

int main(int argc, char **argv)
{
  struct mecha_abi_report report;
  const char *output_path = (argc > 1) ? argv[1] : "abi_report.bin";
  FILE *file;

  mecha_abi_probe_fill(&report);

  if (!mecha_abi_probe_is_valid(&report)) {
    (void)fprintf(stderr, "abi_probe: relatorio invalido (checksum)\n");
    return 1;
  }

  file = fopen(output_path, "wb");
  if (file == NULL) {
    (void)fprintf(stderr, "abi_probe: nao foi possivel abrir %s\n", output_path);
    return 1;
  }
  if (fwrite(&report, sizeof report, 1U, file) != 1U) {
    (void)fclose(file);
    (void)fprintf(stderr, "abi_probe: escrita incompleta\n");
    return 1;
  }
  (void)fclose(file);

  (void)printf("target          %s\n", MECHA_TARGET_ID);
  (void)printf("char/short/int  %u/%u/%u bytes\n",
               report.char_bits / 8U, report.short_bytes, report.int_bytes);
  (void)printf("long/long long  %u/%u bytes\n",
               report.long_bytes, report.long_long_bytes);
  (void)printf("ptr/size_t      %u/%u bytes\n", report.ptr_bytes, report.size_t_bytes);
  (void)printf("mecha_size_t    %u bytes\n", report.mecha_size_t_bytes);
  (void)printf("endian          %s\n", report.endian_little ? "little" : "big");
  (void)printf("max_align       %u\n", report.max_align);
  (void)printf("sprite_cmd      %u bytes (priority @ %u)\n",
               report.sizeof_sprite_cmd, report.offsetof_sprite_cmd_priority);
  (void)printf("by-value call   %u (esperado 6)\n", report.by_value_call_result);
  (void)printf("escrito         %s (%u bytes)\n", output_path, MECHA_ABI_PROBE_BYTES);

  return (report.by_value_call_result == 6U) ? 0 : 2;
}
