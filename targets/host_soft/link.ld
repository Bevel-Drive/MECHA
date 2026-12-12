/* SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0 */
/* MECHA — alvo host_soft: build HOSPEDADO, sem linker script proprio.
 *
 * Este arquivo existe porque `toolchain.linker_script` e obrigatorio no .ads. Em alvo
 * hosted, quem resolve o layout e o linker do sistema (ld via cc). Se um dia o alvo
 * virar freestanding, este arquivo vira o script de verdade.
 */
