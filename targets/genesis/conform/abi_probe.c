/* SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0 */
/* MECHA — sonda de ABI, transporte do alvo Sega Genesis.
 *
 * Nao existe stdout no Genesis. O relatorio vai para a SRAM do cartucho, que o
 * emulador persiste em um arquivo .srm. O runner faz o dump e o
 * tools/conform_compare.zig le. Ver docs/specs/abi-probe.md §4.
 *
 * Layout na SRAM (save_ram do mecha.ads: base 0x200000, 64 KiB):
 *   0x200000 + 0x00..0x27   relatorio (40 bytes)
 *   0x200040                marcador de conclusao (word)
 */
#include "mecha_abi_probe.h"

#define MECHA_GENESIS_SRAM_BASE   0x00200000UL
#define MECHA_GENESIS_SRAM_MARKER 0x00200040UL
#define MECHA_GENESIS_SRAM_DONE   0x4D454348UL /* "MECH" */

/* Chamada pelo startup da RAL depois de inicializar pilha e RAM.
 * Enquanto o `ral/genesis` nao existe, este arquivo e o alvo do link do
 * perfil `conformance`. */
void mecha_genesis_abi_probe_run(void)
{
  struct mecha_abi_report report;
  volatile uint8_t *destination =
      (volatile uint8_t *)(uintptr_t)MECHA_GENESIS_SRAM_BASE;
  volatile uint32_t *marker =
      (volatile uint32_t *)(uintptr_t)MECHA_GENESIS_SRAM_MARKER;
  const uint8_t *source;
  uint16_t index;

  mecha_abi_probe_fill(&report);
  source = (const uint8_t *)&report;

  /* Byte a byte: escrita de palavra em SRAM exigiria endereco par garantido. */
  for (index = 0U; index < (uint16_t)MECHA_ABI_PROBE_BYTES; index++) {
    destination[index] = source[index];
  }

  if (!mecha_abi_probe_is_valid(&report)) {
    *marker = 0x00000000UL; /* relatorio invalido: marcador fica zerado */
    for (;;) {
    }
  }

  *marker = MECHA_GENESIS_SRAM_DONE;
  for (;;) {
  }
}
