/* SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0 */
/* MECHA — Runtime Adaptation Layer: contrato unico entre core e alvo.
 *
 * Regras (docs/02-arquitetura.md §3, docs/adr/0003-ral-link-time.md):
 *  - Exatamente UMA definicao de `mecha_ral` por binario, no alvo.
 *  - `src/core` inclui ESTE header e nada de plataforma.
 *  - Funcoes nao bloqueiam, exceto as nomeadas `*_wait_*`.
 *  - Sem retorno de erro: infalivel ou `*_try_` com `mecha_status`.
 *  - Nenhum campo aqui existe sem um campo correspondente no .ads ou .gds.
 */
#ifndef MECHA_RAL_H
#define MECHA_RAL_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/* ------------------------------------------------------------------------- */
/* Tipos de valor compartilhados                                             */
/* ------------------------------------------------------------------------- */

typedef enum {
  MECHA_STATUS_OK = 0,
  MECHA_STATUS_INVALID_ARGUMENT,
  MECHA_STATUS_OUT_OF_MEMORY,
  MECHA_STATUS_UNSUPPORTED_CAPABILITY,
  MECHA_STATUS_ASSET_CORRUPT,
  MECHA_STATUS_IO_FAILURE
} mecha_status;

typedef struct {
  uint8_t r;
  uint8_t g;
  uint8_t b;
  uint8_t a;
} mecha_rgb8;

typedef struct {
  int16_t width_px;
  int16_t height_px;
} mecha_extent_px;

typedef struct {
  int16_t x_px;
  int16_t y_px;
} mecha_point_px;

/* Indice de slot de VRAM; vem de vram.layout[].id no .gds. */
typedef uint8_t mecha_vram_slot;

/* Identificadores de plano; vem de planes[].id no .gds. */
typedef uint8_t mecha_plane_id;

/* Tileset logico. `slot` e resolvido pelo .gds, nao pelo jogo. */
typedef struct {
  mecha_vram_slot slot;
  uint16_t first_tile;
  uint16_t tile_count;
} mecha_tileset_handle;

/* Comando de sprite: campos 1:1 com sprites.attributes no .gds. */
typedef struct {
  int16_t x_px;
  int16_t y_px;
  mecha_tileset_handle tileset;
  uint16_t tile_start;
  mecha_extent_px size_tiles;
  uint8_t palette;
  uint8_t priority;
  bool flip_h;
  bool flip_v;
} mecha_sprite_cmd;

/* Estado abstrato de input, normalizado entre alvos. */
typedef struct {
  int16_t axis_x;
  int16_t axis_y;
  uint16_t buttons_down;
  uint16_t buttons_pressed;
  uint16_t buttons_released;
} mecha_input_state;

/* Pedido de audio; semantica por alvo, unidades declaradas no .ads. */
typedef struct {
  uint8_t voice;
  uint8_t left_volume;
  uint8_t right_volume;
  uint16_t freq_hz;
  uint16_t duration_frames;
} mecha_audio_cmd;

typedef struct {
  const char *game_title;
  const char *game_code;
  uint32_t random_seed;
  uint16_t frame_rate_hz;
} mecha_boot_config;

/* ------------------------------------------------------------------------- */
/* Contrato                                                                  */
/* ------------------------------------------------------------------------- */

/* Implementada por cada alvo em targets/<alvo>/ral/. Ver mecha_ral.c. */
typedef struct mecha_ral_dispatch {
  /* Identidade do alvo; deve casar com `id` do .ads. */
  const char *target_id;

  /* Capacidades resolvidas em build-time; NULL nunca. */
  mecha_extent_px video_base_resolution;
  uint16_t video_scanlines_per_frame;
  uint16_t sprite_max_per_scanline;
  /* u16, nao u8: uma paleta 8bpp tem 256 entradas e 256 nao cabe em uint8_t.
   * Descoberto ao implementar a primeira RAL. */
  uint16_t palette_entries;

  /* Ciclo de vida. `init` e idempotente e fatal em erro. */
  void (*init)(const mecha_boot_config *config);
  void (*shutdown)(void);

  /* Video: semantica definida pelo pipeline_model do .gds. */
  void (*video_begin_frame)(void);
  void (*video_end_frame)(void);
  void (*video_wait_vblank)(void);
  void (*video_upload_tiles)(mecha_vram_slot slot, const void *data, uint32_t byte_count);
  void (*video_set_palette)(mecha_vram_slot slot, const mecha_rgb8 *colors, uint16_t color_count);
  void (*video_set_plane_scroll)(mecha_plane_id plane, int16_t x_px, int16_t y_px);
  /* Escreve entradas do mapa de tiles do plano (entry_bits no .gds).
   * Adicionado em S3: sem isto um pipeline tile_sprite_scanline nao tem como
   * posicionar tiles, e o contrato seria inutilizavel. Entradas sao opacas para o
   * core — a largura vem de planes[].entry_bits. */
  void (*video_upload_map)(mecha_plane_id plane, const void *entries, uint16_t entry_count);
  void (*video_clear_sprites)(void);
  void (*video_draw_sprite)(const mecha_sprite_cmd *command);

  /* Tempo. Conta frames logicos, nao tempo de parede. */
  uint32_t (*time_frame_count)(void);

  /* Input: normalizado; ausencia de botao = 0, nunca -1. */
  void (*input_poll)(mecha_input_state *out_state);

  /* Audio: entrega de comandos; drenagem e responsabilidade do alvo. */
  void (*audio_submit)(const mecha_audio_cmd *commands, uint16_t command_count);

  /* Debug: unico canal de escrita textual permitido no projeto. */
  void (*debug_write)(const char *text, uint16_t byte_count);
  void (*fatal)(const char *expression, const char *file, uint32_t line);
} mecha_ral_t;

extern const mecha_ral_t mecha_ral;

/* ------------------------------------------------------------------------- */
/* Helpers portateis sobre o contrato                                        */
/* ------------------------------------------------------------------------- */

/* Retorna a resolucao visivel, ja descontado o overscan do .gds. */
mecha_extent_px mecha_ral_visible_resolution(void);

/* Compara o target_id com o id esperado; usado pela conformidade nivel 1. */
bool mecha_ral_matches_target(const char *expected_target_id);

#ifdef __cplusplus
}
#endif

#endif /* MECHA_RAL_H */
