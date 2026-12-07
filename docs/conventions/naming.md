# Convenções de nomes

> Estas regras são **verificadas por CI** (`tools/lint-names`), não são sugestões.

## 1. Princípio

Um nome deve responder, sem consultar o código: **o que é**, **de quem é**, **o que faz**,
**com que unidades**. Nomes que exigem contexto mental são bugs de nomenclatura.

## 2. Prefixos por camada

| Camada | Prefixo | Exemplo |
|---|---|---|
| core | `mecha_` | `mecha_scene_advance` |
| RAL (interface) | `mecha_ral_` | `mecha_ral` (struct), `mecha_ral_video_*` |
| RAL (implementação por alvo) | `mecha_<target>_` | `mecha_genesis_vdp_write_word` |
| build (Zig) | `mecha_build_` | `mecha_build_resolve_target` |
| tool (Zig) | `mecha_tool_` | `mecha_tool_atlas_pack` |
| Lua (bindings) | `mecha.*` | `mecha.scene.spawn` |

Nunca: `g_`, `s_`, `p_` como prefixo de variável global (use o módulo), nem `m_` de membro.

## 3. Estrutura obrigatória de função

```
mecha_<módulo>_<verbo><Objeto>[_<qualificador>]
```

```c
/* ✅ */
mecha_tile_plane_set_scroll(plane, x_px, y_px);
mecha_audio_voice_submit(voice, const mecha_pcm_block *block);
mecha_sprite_try_reserve(uint16_t count, uint16_t *out_first_index);
mecha_render_is_frame_complete(void);

/* ❌ */
tile_scroll();                    /* módulo ausente */
MechaDrawSprite();                /* caixa errada */
mecha_do_update();                /* verbo vazio */
mecha_sprite_manager_get();       /* "manager" proibido */
mecha_util_clamp();               /* "util" proibido; use mecha_math_clamp */
mecha_render();                   /* o que renderiza? verbo ausente */
```

## 4. Verbos permitidos (lista fechada)

`init`, `shutdown`, `create`, `destroy`, `load`, `unload`, `get`, `set`, `try_`, `is_`,
`has_`, `begin_`, `end_`, `submit`, `flush`, `wait_`, `draw`, `bind`, `reserve`, `release`,
`advance`, `tick`, `encode`, `decode`, `resolve`, `measure`, `describe`, `validate`,
`reset`, `push`, `pop`, `upload`, `download`.

Qualquer outro verbo exige justificativa no PR. `update`, `process`, `handle`, `perform`,
`do`, `run`, `execute` são **proibidos**.

## 5. Tipos

| Categoria | Formato | Exemplo |
|---|---|---|
| struct de valor | `mecha_<nome>_t` | `mecha_vec2_t` |
| struct de config | `mecha_<nome>_config` | `mecha_scene_config` |
| handle opaco | `mecha_<nome>_handle` | `mecha_tileset_handle` |
| enum | `mecha_<nome>` | `mecha_status` |
| membro de enum | `MECHA_<NOME>` | `MECHA_STATUS_OK` |
| macro de capability | `MECHA_HAS_<CAP>` | `MECHA_HAS_VIDEO_TILE_PLANES(n)` |
| identificador de VRAM | `MECHA_VRAM_<SLOT>` | `MECHA_VRAM_SLOT_TILESET_0` |
| tipo Zig | `Me​cha<PascalCase>` | `MechaTarget` |
| arquivo | `snake_case.c/.h` | `mecha_tile_plane.c` |

C++ (quando existir para ferramentas): `namespace mecha`, `struct`/`class` em `PascalCase`,
métodos em `snake_case`.

## 6. Unidades

**Toda** grandeza numérica carrega unidade no identificador:

`_px` pixels · `_tile` tiles · `_byte`/`_bytes` · `_ms` milissegundos · `_us` microssegundos ·
`_frames` · `_hz` hertz · `_bits` · `_idx` índice · `_count` contagem · `_len` comprimento.

```c
/* ✅ */ int16_t camera_x_px; uint32_t frame_budget_us; uint8_t tile_idx;
/* ❌ */ int16_t camera_x;     uint32_t budget;           uint8_t tile;
```

Exceção: tipos matemáticos (`mecha_vec2_t.x`), onde a unidade é a do contexto.

## 7. Booleanos e predicados

`is_` para estado, `has_` para posse/capacidade, `can_` para possibilidade.
Nunca `flag_`, `enable`, `active` como nome de variável booleana solta:
`shader_cache_is_dirty`, `has_vblank_irq`, `can_use_dma`.

## 8. Arquivos e diretórios

```
src/core/mecha_<módulo>.c        mecha_scene.c
src/core/mecha_<módulo>.h        mecha_scene.h
src/ral/host/mecha_ral_host.c    implementação
targets/genesis/mecha.ads        alvo
targets/genesis/mecha.gds        vídeo
targets/genesis/ral/vdp.c        driver de hardware
tests/conformance/genesis/*.c
```

Um arquivo = um módulo. Se o nome do arquivo tem `and`, o módulo está errado.

## 9. Proibições (falha de CI)

1. Abreviações não-universais: `mgr`, `ctx` (use `context`), `buf` (use `buffer`),
   `len` só como sufixo, `val`, `tmp`, `aux`, `foo`, `data` como nome de parâmetro.
2. Nomes com mais de 4 palavras (`mecha_video_hardware_scanline_interrupt_handler_request`
   → quebre em módulo).
3. `#define` sem prefixo `MECHA_`.
4. Identificador terminando com `Impl`, `Internal`, `Helper`, `Manager`, `Wrapper`.
5. Palavras-chave do padrão como nome de macro (`MECHA_BOOLEAN` para `_Bool` é aceito só em
   header de compatibilidade explicitamente marcado).
6. Comentário que repete o nome da função — ver `docs/conventions/coding-style-c.md` §6.
