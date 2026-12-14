/* SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0 */
/* MECHA — regressao dos dois bugs de composicao encontrados na revisao de 2026-12.
 *
 *  1. Plano cujo mapa nunca foi carregado fica todo tile 0. Se tile 0 for opaco, ele
 *     pinta por cima do plano anterior. O jogo "funcionava" e a imagem estava errada.
 *  2. Sem `% MAP_COLS`, a coluna 64 de um mapa de 64 colunas le a LINHA seguinte: a
 *     imagem cisalha em diagonal e, perto do fim, o indice passa do array.
 *
 * Exit 0 = os dois comportamentos estao corretos.
 */
#include "../ral/ral.h"

#include <stdio.h>
#include <string.h>

#define MAP_ENTRIES (MECHA_HOST_SOFT_MAP_COLS * MECHA_HOST_SOFT_MAP_ROWS)

#define VALUE_EMPTY 0u
#define VALUE_BORDER 2u
#define VALUE_ROW_ONE 3u

static uint8_t g_tiles[3 * MECHA_HOST_SOFT_TILE_BYTES];
static uint16_t g_map[MAP_ENTRIES];
static const mecha_rgb8 g_palette[4] = {
    { 0u, 0u, 0u, 0u }, { 255u, 0u, 0u, 255u }, { 0u, 255u, 0u, 255u }, { 0u, 0u, 255u, 255u }
};

static void build(void)
{
  (void)memset(g_tiles, VALUE_EMPTY, MECHA_HOST_SOFT_TILE_BYTES);
  (void)memset(&g_tiles[MECHA_HOST_SOFT_TILE_BYTES], VALUE_BORDER, MECHA_HOST_SOFT_TILE_BYTES);
  (void)memset(&g_tiles[2 * MECHA_HOST_SOFT_TILE_BYTES], VALUE_ROW_ONE,
               MECHA_HOST_SOFT_TILE_BYTES);

  for (uint32_t index = 0u; index < MAP_ENTRIES; index++) {
    const uint32_t column = index % MECHA_HOST_SOFT_MAP_COLS;
    const uint32_t row = index / MECHA_HOST_SOFT_MAP_COLS;
    if (column != 0u) {
      g_map[index] = 0u; /* tile vazio */
    } else {
      g_map[index] = (uint16_t)(row == 1u ? 2u : 1u);
    }
  }
}

int main(void)
{
  mecha_boot_config config;
  uint32_t failures = 0u;
  const uint8_t *framebuffer;

  (void)memset(&config, 0, sizeof config);
  config.frame_rate_hz = 60u;

  build();
  mecha_ral.init(&config);
  mecha_ral.video_upload_tiles(0u, g_tiles, (uint32_t)sizeof g_tiles);
  mecha_ral.video_set_palette(0u, g_palette, 4u);
  mecha_ral.video_upload_map(0u, g_map, (uint16_t)MAP_ENTRIES);
  /* Plano B deliberadamente NAO carregado: o default tem que ser inofensivo. */

  mecha_ral.video_begin_frame();
  mecha_ral.video_set_plane_scroll(0u, 0, 0);
  mecha_ral.video_end_frame();
  framebuffer = mecha_host_soft_framebuffer();

  if (framebuffer[0] != VALUE_BORDER) {
    (void)printf("FALHA camada: fb[0]=%u, esperado %u (plano B cobriu o plano A)\n",
                 (unsigned)framebuffer[0], (unsigned)VALUE_BORDER);
    failures++;
  }
  if (framebuffer[8] != VALUE_EMPTY) {
    (void)printf("FALHA camada: fb[8]=%u, esperado %u (tile vazio nao e transparente)\n",
                 (unsigned)framebuffer[8], (unsigned)VALUE_EMPTY);
    failures++;
  }

  /* 500/8 = 62: a coluna 63 fica na borda direita, e x=16 cai na coluna 64. */
  mecha_ral.video_begin_frame();
  mecha_ral.video_set_plane_scroll(0u, 500, 0);
  mecha_ral.video_end_frame();

  if (framebuffer[16] != VALUE_BORDER) {
    (void)printf("FALHA wrap: fb[16]=%u, esperado %u (leu a linha seguinte: cisalhamento)\n",
                 (unsigned)framebuffer[16], (unsigned)VALUE_BORDER);
    failures++;
  }

  mecha_ral.shutdown();
  if (failures == 0u) {
    (void)printf("layers: ok (composicao de planos e wrap do mapa)\n");
  }
  return (int)failures;
}
