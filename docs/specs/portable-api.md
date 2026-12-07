# Spec: API portátil (`mecha-core`)

## 1. Princípio

A API portátil é **gated por capability**, não por plataforma. Não existe `#ifdef GBA`.
Existe `#if MECHA_HAS_VIDEO_TILE_PLANES(2)`. O conjunto de macros `MECHA_HAS_*` é **gerado**
pelo `mecha-build` a partir do `.ads`/`.gds` e escrito em `build/<target>/generated/mecha_caps.h`.

Consequência: se um jogo usa uma capability ausente, o erro é um `#error` com o caminho do
campo do `.gds` que falta. Nunca um crash em runtime.

## 2. Camadas de API

```
mecha/core.h        sempre disponível          matemática, memória, ECS, tempo, log
mecha/fb.h          framebuffer_chunky        escrita de pixel, paleta como lookup
mecha/tile.h        tile_sprite_scanline      planos, sprites, paleta
mecha/mesh.h        rasterizer_*              malhas, estado de pipeline
mecha/shader.h      rasterizer_programmable   shaders
mecha/audio.h       sempre (modo degradado)   voz, envelope, streaming
mecha/input.h       sempre                    estado abstrato
```

`mecha/fb.h`, `mecha/tile.h`, `mecha/mesh.h`, `mecha/shader.h` **não podem existir no mesmo
build**. O build escolhe um e falha se o `.gds` não casar com o `render_profile` do jogo.

## 3. Nomenclatura (normativa)

Formato: `mecha_<módulo>_<verbo><Objeto>[_<qualificador>]`

| Prefixo de verbo | Semântica | Retorno |
|---|---|---|
| `init` | inicializa, idempotente, falha alto | `void` (aborta) ou `mecha_status` |
| `create` / `destroy` | ciclo de vida com recurso | handle |
| `get` / `set` | acesso a estado, nunca bloqueia | valor |
| `try_` | pode falhar sem abortar | `mecha_status` |
| `is_` / `has_` | predicado, sem efeito | `bool` |
| `begin_` / `end_` | delimita um escopo, pareado obrigatório | `void` |
| `submit` | entrega dados para processamento assíncrono | `void` |
| `flush` | força sincronização | `void` |
| `wait_` | bloqueia (único verbo que pode bloquear) | `void` |
| `encode` / `decode` | serialização | `mecha_status` |
| `resolve` | transforma dado de build em plano executável | struct |

**Proibido:** `handle*`, `process*`, `update*` (genérico), `manager`, `helper`, `util`,
`do_*`, `perform_*`, `*Impl`. Se precisar de "update", o nome é `mecha_scene_advance` ou
`mecha_animation_tick`.

**Parâmetros:** `mecha_<tipo>_t *out_<nome>` para saída, `<nome>_in` só quando ambíguo.
Unidades no nome: `delta_ms`, `width_px`, `offset_bytes`, `freq_hz`.

## 4. Exemplo: vídeo tile-based

```c
#include "mecha/tile.h"

/* Orçamento declarado no .gds; o build falha se não houver VRAM. */
typedef struct {
  mecha_tileset_handle tileset;
  mecha_tilemap_handle map;
} level_gfx;

void level_gfx_load(level_gfx *gfx, const level_asset *asset)
{
  /* .gds declara allocation: static ⇒ slots fixos, zero alocação em runtime */
  gfx->tileset = mecha_tile_tileset_load(MECHA_VRAM_SLOT_TILESET_0, asset);
  gfx->map     = mecha_tile_map_load(MECHA_VRAM_SLOT_MAP_BACKGROUND_A, asset);
}

void level_gfx_present(const level_gfx *gfx, int16_t camera_x_px)
{
  mecha_tile_plane_set_scroll(MECHA_PLANE_BACKGROUND_A, camera_x_px, 0);
  mecha_tile_tileset_bind(gfx->tileset);
}

/* Sprite: o chamador declara a prioridade explicitamente —
   esconder o limite por scanline seria mentir para o jogo. */
void player_gfx_present(const player *p)
{
  mecha_sprite_cmd cmd = {
    .x_px     = (int16_t)(p->x_px - 8),
    .y_px     = (int16_t)(p->y_px - 16),
    .tileset  = MECHA_TILESET_PLAYER,
    .tile_start = p->anim_frame * 4U,
    .size     = {2, 3},
    .palette  = 0,
    .priority = 1,
    .flip_h   = p->facing_left,
    .flip_v   = false,
  };
  mecha_tile_sprite_draw(&cmd);
}
```

## 5. Alocação

```c
/* mecha/core.h */
void *mecha_alloc(size_t bytes, size_t alignment);           /* arena do .ads */
void  mecha_alloc_reset(void);
size_t mecha_alloc_bytes_remaining(void);
/* NÃO existe mecha_free(). Alvos sem heap (heap.policy: none) não compilam isto. */
```

Justificativa: em GBA/Genesis/SNES, `free` é um gerador de fragmentação e de bugs de
frametime. Jogos MECHA usam arenas por fase de carregamento (nível, tela, áudio).

## 6. Erros

```c
typedef enum {
  MECHA_STATUS_OK = 0,
  MECHA_STATUS_INVALID_ARGUMENT,
  MECHA_STATUS_OUT_OF_MEMORY,
  MECHA_STATUS_UNSUPPORTED_CAPABILITY,
  MECHA_STATUS_ASSET_CORRUPT,
  MECHA_STATUS_IO_FAILURE,
} mecha_status;

const char *mecha_status_describe(mecha_status status);   /* string em .rodata */
```

`MECHA_STATUS_UNSUPPORTED_CAPABILITY` só deve ser *alcançável* em host (assets externos);
em alvos console ele é impossível por construção (gating de build).

## 7. Determinismo

- Sem `rand()`: `mecha_random_next(mecha_rng *)` com PRNG especificado (xoshiro128**).
- Sem dependência de `float` em alvos sem FPU sem `MECHA_HAS_FPU`.
- Nenhuma função do core pode depender de endereço de ponteiro ou ordem de alocação.
- O mesmo save state deve produzir o mesmo frame: isso é testado em `tests/conformance`.
