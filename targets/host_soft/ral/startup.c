/* SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0 */
/* MECHA — alvo host_soft: boot. Build HOSPEDADO (o crt0 e do sistema), mas a config
 * de boot e do MECHA: um driver de teste nao deve inventar semente nem taxa de frame. */
#include "ral.h"

#include <string.h>

void mecha_host_soft_boot(mecha_boot_config *config)
{
  if (config == NULL) {
    return;
  }

  (void)memset(config, 0, sizeof *config);
  config->game_title = "conform-level1";
  config->game_code = "CONF";
  config->random_seed = 0x4D454348UL; /* "MECH": deterministico por contrato */
  config->frame_rate_hz = 60U;
}
