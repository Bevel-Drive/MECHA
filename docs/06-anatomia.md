# 06 — Anatomia: do `.ads` ao pixel

> **Para quem vai ler o código.** Percorre o caminho real de um dado dentro do MECHA, parada
> por parada, com o arquivo que você precisa abrir em cada uma.
>
> Pré-requisito: `docs/05-por-que-assim.md`. Sem o raciocínio, o código parece arbitrário.

---

## 1. O caminho completo em uma página

Vamos seguir **um alvo**: `mecha.host_soft`. Tudo que acontece com ele acontece com
qualquer outro.

```
targets/host_soft/mecha.ads   ─┐
targets/host_soft/mecha.gds   ─┤
                               │
                    ①  modelo  ▼  src/build/model.zig
                               │  (dado vira tipo Zig)
                    ② validação ▼  tools/validate.zig + model.validate*
                               │  (estrutura + semântica)
                               │
        ┌──────────────────────┼───────────────────────┐
        ▼                      ▼                       ▼
③ plan (resolver.zig)   ④ caps (emit/caps.zig)   ⑤ assets (src/tool/*)
   ToolchainPlan           mecha_caps.h              .mts empacotado
        │                      │                       │
        │                      ▼                       │
        │              ⑥ RAL (targets/host_soft/ral/ral.c)
        │                      │
        │                      ▼
        │              ⑦ API portátil (src/core/)
        │                      │
        │                      ▼
        │              ⑧ jogo (games/bounce.c) ──────┘
        │                      │
        └──────────────► ⑨ conformidade (conformance.zig) ◄── pixels
                               (prova que o alvo faz o que o .ads declara)
```

## 2. A regra de leitura

Todo arquivo do projeto responde **uma pergunta**. Se você não sabe qual, o arquivo está mal
posicionado.

| Arquivo | Pergunta que responde | Linhas |
|---|---|---|
| `targets/*/mecha.ads` | que máquina é esta? | ~110 |
| `targets/*/mecha.gds` | como esta máquina desenha? | ~130 |
| `src/build/model.zig` | como esses dados viram tipos verificáveis? | 964 |
| `tools/validate.zig` | os dados fazem sentido juntos? | 140 |
| `src/build/resolver.zig` | como estes dados viram comando de compilador? | 620 |
| `src/build/emit/caps.zig` | o que o código portátil pode assumir? | 352 |
| `src/build/conformance.zig` | o alvo faz mesmo o que foi declarado? | 379 |
| `targets/*/ral/ral.c` | como falar com este hardware? | 374 |
| `src/core/` | o que o jogo pode chamar? | ~100 |
| `src/tool/` | como converter arte de PC para o formato do alvo? | ~900 |

---

## 3. As nove paradas

### ① O alvo — `targets/host_soft/mecha.ads` e `mecha.gds`

Abra os dois. São o retrato do hardware, em ZON (subconjunto da sintaxe de Zig), com
comentários.

No `.ads`: CPU, clock, endianness, largura de barramento, regiões de memória, pilha, heap,
toolchain, boot, artefatos.

```zig
.cpu = .{ .{ .id = "main", .role = .main, .core = "intel.x86_64",
             .endianness = .little, .address_bus_bits = 48, ... } },
```

No `.gds`: modelo de pipeline, resolução, paleta, formato de tile, planos, sprites, VRAM,
efeitos presentes — e **`absent[]`**, o que o hardware não faz.

```zig
.video = .{ .pipeline_model = .tile_sprite_scanline, ... },
.absent = .{ "alpha_blend", "rotation_scaling", "z_buffer", ... },
```

**O que observar:** `vram.layout` dá nomes (`tile_area`, `map_a`). Esses nomes vão virar
macros no passo ④ e o jogo vai usá-los. Nada de índice numérico.

**Se errar aqui:** o erro aparece longe daqui. Um `.gds` com 2 planos e um jogo que usa 4
falha no passo ④, não aqui.

### ② O modelo — `src/build/model.zig`

Este arquivo **é o schema**. Não existe JSON Schema paralelo: os tipos Zig são a regra.

```zig
pub const Region = struct {
    id: []const u8 = "",
    kind: RegionKind = .work_ram,
    base: u64 = 0,
    ...
};
```

Três coisas que ele faz por você, de graça:

1. **Campo desconhecido = erro.** O parser ZON recusa o que não está no tipo. Um `.ads` com
   `clock_hz` escrito `clock` não compila — em vez de ser ignorado em silêncio.
2. **Enum fechado.** `.endianness = .middle` não existe; falha na hora.
3. **Default = opcional.** Campo com valor default pode ser omitido no arquivo; campo sem
   default é obrigatório, e o parser cobra.

E metade das regras semânticas, em `validateAds` / `validateGds`:

```zig
// regiões não se sobrepõem
if (!overlap and !flagged) report.add(file, "memory.regions: \"{s}\" e \"{s}\" se sobrepoem", ...);
// entry_layout tem que somar entry_bits
if (sum != plane.entry_bits) report.add(...);
// effects ∩ absent = ∅
```

**O que observar:** `pub const required` no topo de `Ads` e `Gds`. É a lista de campos
obrigatórios, usada pelo gerador de schema (para editores) e pelo validador.

### ③ A resolução — `src/build/resolver.zig` → `plan.zig`

Aqui o dado vira **comando de compilador**. O resultado tem nome: `ToolchainPlan`.

```sh
$ zig build plan -Dtarget-id=mecha.host_soft
.{
    .plan_version = 1,
    .target = "mecha.host_soft",
    .binary_abi = "mecha.host.sysv",
    .caps_hash = "37ec19a729e7f9c1",
    .toolchain = .{
        .family = "gcc",
        .programs = .{
            .{ .role = "cc", .binary = "x86_64-linux-gnu-gcc", .pin_ok = true },
            .{ .role = "as", .binary = "x86_64-linux-gnu-as", .pin_ok = true },
            ...
        },
    },
    .compiler_flags = .{ "-std=c99", "-Wall", "-Wextra", "-Wconversion", "-Werror" },
    ...
}
```

**A regra mais importante deste arquivo:** o resolver é **função pura** de
(`.ads`, `.gds`, perfil, versão do plano). Não abre arquivo, não consulta `PATH`, não faz
glob. É por isso que:

- o plano é testável por snapshot;
- o `caps_hash` é reproduzível;
- dois builds em máquinas diferentes dão o mesmo resultado.

**Consequência prática:** `sources` são **padrões** (`targets/host_soft/ral/*.c`), não listas
de arquivo. Quem expande é o emissor — a única camada que pode ver o disco (ADR 0007).

Antes de emitir, quatro invariantes:

1. toda `requires_capabilities` da RAL é satisfeita pelo `.gds`;
2. nenhum caminho sai da raiz do repositório (`..`);
3. nenhuma flag tem metacaractere de shell;
4. alvo `playable`+ em `release` tem pin de toolchain.

### ④ As capabilities — `src/build/emit/caps.zig`

Este é o passo que **liga o hardware ao código portátil**. Ele gera um header C com sete
seções:

```
/* --- Identidade --- */              MECHA_TARGET_ID, MECHA_CAPS_HASH
/* --- ABI --- */                     MECHA_ABI_CHAR_BIT, SIZE_T_BITS, ENDIAN_LITTLE, ...
/* --- Pipeline grafico --- */        MECHA_PIPELINE_MODEL
/* --- Video --- */                   MECHA_VIDEO_WIDTH_PX, REFRESH_HZ_X100, ...
/* --- Memoria --- */                 MECHA_MEMORY_WORK_RAM_BYTES
/* --- Planos e slots de VRAM --- */  MECHA_PLANE_BACKGROUND_A, MECHA_VRAM_SLOT_TILE_AREA
/* --- Capabilities --- */            MECHA_HAS_VIDEO_ALPHA_BLEND, MECHA_HAS_TILE_PIPELINE
```

Três exemplos do que ele **deriva** (nunca inventa):

| Macro | De onde vem |
|---|---|
| `MECHA_ABI_SIZE_T_BITS` | maior `memory.regions[].size` — 16/32/64 bits (MSL R4) |
| `MECHA_ABI_MAX_ALIGN` | `src/build/abi_facts.zig`, indexado por `toolchain.abi`. **ABI desconhecida falha o build** |
| `MECHA_HAS_VIDEO_SPRITES_PER_LINE(n)` | `sprites.max_per_scanline` do `.gds` |

**O que observar:** o header gerado diz na primeira linha que é gerado. Se ele estiver
errado, o bug é no gerador — nunca no `.h` (AGENTS.md §11).

### ⑤ Os assets — `src/tool/` e `tools/assets.zig`

Caminho paralelo. `PNG` do artista entra, `.mts` do alvo sai:

```
PNG → decode (png.zig) → quantize (median cut inteiro) → tilepack (planar/chunky) → .mts
```

Por que existe: o Genesis não tem inflate, não tem a paleta do PC e não tem tile chunky. A
conversão **tem** que acontecer no build.

Determinismo é requisito, não luxo: a quantização é toda em inteiro, porque `float` muda de
resultado entre x86-64 e ARM64 e o golden deixaria de valer.

### ⑥ A RAL — `targets/host_soft/ral/ral.c`

Aqui termina o dado e começa o hardware. O arquivo implementa a struct `mecha_ral_t`
inteira — o compilador não deixa faltar função.

```c
const mecha_ral_t mecha_ral = {
    .target_id = "mecha.host_soft",
    .video_base_resolution = { .width_px = 320, .height_px = 240 },
    .init = mecha_host_soft_init,
    .video_upload_map = mecha_host_soft_video_upload_map,
    ...
};
```

E no topo, a conferência que faz o `.gds` mandar:

```c
#if MECHA_VIDEO_WIDTH_PX != MECHA_HOST_SOFT_WIDTH
#error "mecha.gds declara largura diferente da RAL de host_soft"
#endif
```

**Se você mudar o `.gds` sem mudar a RAL, isto quebra o build.** É de propósito.

### ⑦ A API portátil — `src/core/`

O jogo não vê `mecha_ral`. Vê `mecha/core.h` e `mecha/tile.h`.

```c
mecha_tileset_handle mecha_tile_tileset_load(mecha_vram_slot slot, const void *tiles, ...);
void mecha_tile_plane_set_scroll(mecha_plane_id plane, int16_t x_px, int16_t y_px);
void mecha_tile_sprite_draw(const mecha_sprite_cmd *command);
```

E o gate que impede o impossível:

```c
#if !MECHA_HAS_TILE_PIPELINE
#error "mecha/tile.h exige pipeline_model tile_sprite_scanline (ver mecha.gds)"
#endif
```

Um alvo `rasterizer_programmable` **não tem esse header**. Não é erro de runtime: o arquivo
não existe para ele.

O núcleo é pequeno de propósito: `mecha_core.c` (57 linhas) e `mecha_tile.c` (46). Nenhuma
lógica de hardware, nenhuma política de jogo — só despacho.

### ⑧ O jogo — `targets/host_soft/games/bounce.c`

144 linhas, freestanding, e sem um único número de hardware:

```c
g_tileset = mecha_tile_tileset_load(MECHA_VRAM_SLOT_TILE_AREA, g_tileset_data, ...);
mecha_tile_palette_set(MECHA_VRAM_SLOT_PALETTE, g_palette, 4);
mecha_tile_map_load(MECHA_PLANE_BACKGROUND_A, g_map, MAP_ENTRIES);
mecha_tile_plane_set_scroll(MECHA_PLANE_BACKGROUND_A, g_scroll_x, 0);
```

`MECHA_PLANE_BACKGROUND_A` e `MECHA_VRAM_SLOT_TILE_AREA` vieram do `.gds` no passo ④.

O `driver.c` ao lado é o único arquivo com `stdio`. Essa separação é o que vai permitir
levar `bounce.c` para o GBA **sem tocar nele**.

### ⑨ A conformidade — `src/build/conformance.zig` e `tools/conform.zig`

O passo que impede o projeto de mentir para si mesmo.

```sh
$ zig build conform
[host_soft] declaration_valid   pass
[host_soft] abi_probe_report    pending — abi_report.bin ausente
[host_soft] report_integrity    pass
```

O relatório é gravado com **checksum**, e `report_integrity` é um round-trip real:
serializa, parseia de volta, confere o checksum gravado.

E a comparação **pode falhar**: se `cases.zon` declara `pass` e o caso não rodou, o exit
code é 1. A CI inverte o teste — se o runner passar com `cases.zon` adulterado, o build
quebra.

---

## 4. "Quero mudar X, onde toco?"

A pergunta que você vai fazer todo dia.

| Quero… | Vou tocar | NÃO vou tocar |
|---|---|---|
| suportar um console novo | `targets/<novo>/{mecha.ads,mecha.gds,ral/,conform/}` | `src/core/` |
| corrigir um limite errado | `targets/*/mecha.gds` (`limits`, `sprites`) | `src/core/` |
| mudar a resolução | `.gds` + a RAL do alvo (`#error` avisa) | o jogo |
| adicionar uma capability | `capabilities.zig` + `.gds` + teste | o gerador |
| mudar flags de compilador | `targets/*/mecha.ads` (`toolchain.flags`) | `build.zig` |
| melhorar o renderizador | `targets/*/ral/ral.c` | `src/core/` |
| mexer no jogo | `targets/*/games/` | tudo acima |
| mudar a API portátil | `src/core/include/mecha/` + ADR | — |

Regra: se você tocou em duas colunas ao mesmo tempo, provavelmente está fazendo duas
tarefas.

---

## 5. Os comandos e o **que cada um prova**

```sh
zig build validate    # os dados fazem sentido juntos (semântica + vocabulário)
zig build plan        # o alvo vira plano determinístico (função pura)
zig build caps        # o que o código portátil pode assumir
zig build assets      # a arte foi convertida no formato do alvo
zig build conform     # o relatório foi produzido e comparado
zig build test        # modelo, geradores e pipeline de assets
zig build check       # tudo acima que não depende de alvo compilado
```

Nenhum deles é "compilar o projeto". Compilar um alvo depende do **emissor**, que ainda é
um stopgap (ver `docs/issues-backlog.md`).

---

## 6. Exercício de leitura

Para treinar, faça estes três na ordem. Nenhum exige escrever código.

1. **Rastreie uma macro.** Escolha `MECHA_HAS_VIDEO_ALPHA_BLEND` no
   `build/host_soft/generated/mecha_caps.h`. Ache de onde vem o `0` (qual campo do `.gds`,
   qual linha de `caps.zig`), e por que no GBA é `1`.
2. **Quebre de propósito.** No `mecha.gds` do `host_soft`, troque `sprites.mode` para
   `hardware_oam` mantendo `max_per_scanline`. Rode `zig build validate`. Leia a mensagem.
   Desfaça.
3. **Siga um pixel.** Em `bounce.c`, ache onde o sprite é desenhado. Vá até
   `mecha_tile_sprite_draw` → `mecha_ral.video_draw_sprite` → `draw_sprite` em `ral.c` →
   `g_framebuffer`. Esse é o caminho completo, do jogo ao pixel, sem passar por nenhuma
   dependência externa.

Se você conseguiu fazer os três, entendeu a arquitetura. O resto é detalhe.
