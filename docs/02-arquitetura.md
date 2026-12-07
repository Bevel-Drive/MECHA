# 02 — Arquitetura

## 1. Camadas

```
L6  jogo              targets/<t>/games/*.c            escrito pelo usuário
L5  scripting         mecha-lua            opcional   capability: host.scripting.lua
L4  api portátil      mecha-core           C99 puro   capability-gated
L3  ral               mecha-ral-<target>   asm + C    por alvo
L2  build             mecha-build (Zig)    host       .ads/.gds → ToolchainPlan → build.ninja
L1  dados             schemas/*.json       host       contrato de hardware
L0  toolchains        externas             host       gcc/llvm/cc65/sdcc/wla
```

**Direção das dependências:** sempre para baixo. `L4` nunca inclui `L3`. `L3` nunca inclui
`L5`. Violação = build quebrado por script de arquitetura (`tools/check-layers`).

## 2. Unidades e responsabilidades

| Unidade | Linguagem | Pode fazer | Não pode fazer |
|---|---|---|---|
| `mecha-core` | C99 | matemática, ECS, cena, render commands, input abstrato, áudio abstrato | I/O, `malloc`, `stdio`, `time.h`, syscalls |
| `mecha-ral-<t>` | C99 + asm | init de HW, DMA, VRAM, IRQ, timer, input, áudio | lógica de jogo, alocação dinâmica |
| `mecha-build` | Zig | validar `.ads`/`.gds`, resolver `ToolchainPlan`, emitir `build.ninja`, empacotar | gerar código de máquina, implementar DAG/cache (ADR 0007) |
| `mecha-tool` | Zig | assets, atlas, quantização, dump de debug | rodar em alvo |
| `mecha-lua` | C + Lua 5.4 | bindings de gameplay, hot-reload no host | existir em 8/16 bits |

## 3. O contrato central: a RAL

A RAL é uma **struct de funções const**, preenchida em tempo de compilação. Sem vtable
dinâmica, sem ponteiros em runtime em alvos apertados: link-time specialization.

```c
/* src/core/mecha_ral.h — a única superfície que o core conhece */
typedef struct mecha_ral_dispatch {
  const char *target_id;                 /* "sega.genesis" */
  const mecha_gds_video  *video;         /* do .gds resolvido */
  const mecha_ads_memory *memory;        /* do .ads resolvido */

  void      (*init)(const mecha_boot_config *cfg);
  void      (*shutdown)(void);

  /* vídeo — semântica por pipeline_model, não por API gráfica */
  void      (*video_begin_frame)(void);
  void      (*video_end_frame)(void);
  void      (*video_upload_tiles)(uint16_t slot, const void *data, uint16_t bytes);
  void      (*video_set_palette)(uint8_t index, const mecha_rgb8 *colors, uint8_t count);
  void      (*video_set_plane_scroll)(uint8_t plane, int16_t x, int16_t y);
  void      (*video_draw_sprite)(const mecha_sprite_cmd *cmd);
  void      (*video_wait_vblank)(void);

  /* tempo, input, áudio */
  uint32_t  (*time_frame_count)(void);
  void      (*input_poll)(mecha_input_state *out);
  void      (*audio_submit)(const mecha_audio_cmd *cmd, uint16_t count);
} mecha_ral_t;

extern const mecha_ral_t mecha_ral;   /* única definição, por alvo */
```

**Regras:**
- `mecha-core` chama `mecha_ral.video_*` e **nunca** `SDL_*`, `sceGu*`, `GX_*`, `VDP_*`.
- Todo alvo define exatamente uma `const mecha_ral_t mecha_ral;`.
- Funções da RAL são **não-bloqueantes, exceto `*_wait_*`** (nomeadas assim).
- Nenhuma função retorna código de erro: ou é infalível, ou é `*_try_` retornando
  `mecha_status` (ver `docs/conventions/naming.md`).

## 4. Resolução de capacidades

O jogo declara o que precisa; o build valida contra o `.gds`:

```c
/* no jogo */
MECHA_REQUIRE_CAPS(
  MECHA_CAP_VIDEO_TILE_PLANES(2),
  MECHA_CAP_VIDEO_SPRITES_PER_LINE(20),
  MECHA_CAP_PALETTE_ENTRIES(16)
)
```

Falha de capacidade = **erro de build com mensagem nomeando o campo do `.gds`**, nunca
degradação silenciosa. Isso é o que separa um framework sério de um `#ifdef` glorificado.

## 5. Fluxo de build

```
mecha.ads (YAML/JSON) ──┐
                        ├─► schema validation ──► TargetProfile (tipado, Zig)
mecha.gds (YAML/JSON) ──┘                              │
                                                      ▼
                                            capability resolution
                                                      │
                                        ┌─────────────┴─────────────┐
                                        ▼                           ▼
                                  ToolchainPlan                 AssetPlan
                            (cc, flags, ld, objcopy)      (tiles, palettes, audio)
                                        │                           │
                                        └─────────────┬─────────────┘
                                                      ▼
                                              invocação externa
                                        (gcc / clang / cc65 / sdcc)
                                                      ▼
                                        artefato: .elf + .bin + .map
                                                      ▼
                                          conformance runner (CI, emulador)
```

O `ToolchainPlan` é **serializável e imprimível** (`mecha build --explain`). Nenhum flag de
compilador é hardcoded fora do `.ads` e dos perfis de toolchain (`tools/toolchains/*.zig`).

## 6. Alvos suportados: estados

| Estado | Significado | Exigências |
|---|---|---|
| `draft` | `.ads`/`.gds` existem, não valida | — |
| `validated` | schema OK, sem RAL | CI de schema |
| `bootable` | liga e mostra um pixel | conformidade nível 1 |
| `playable` | roda a demo de referência | conformidade nível 2 |
| `certified` | conformidade completa + mapa de memória auditado | conformidade nível 3 |

A matriz fica em `targets/STATUS.md`, gerada por `mecha targets --status` (nunca editada à mão).

## 7. O que fica fora (por decisão)

- Editor visual / IDE de cena — não é o produto.
- Emulador embutido — usar os existentes na CI.
- Backend de CPU próprio — ver ADR 0001.
- Suporte a SDK proprietário — ver ADR 0005.
- 3D em alvos `tile_sprite_scanline` — a API 3D só existe em `rasterizer_*`.
