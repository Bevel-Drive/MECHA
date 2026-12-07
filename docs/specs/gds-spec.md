# Spec: `.gds` — Graphical Data Structure

Versão do schema: `mecha.gds/1` · Validador: `schemas/mecha-gds-1.schema.json`

## 1. Propósito (normativo)

Um `.gds` descreve **como o alvo desenha**. Não descreve shaders, nem a API do MECHA: ele
declara o modelo de pipeline e os limites físicos que a API portátil deve respeitar.

Existe **um `.gds` por caminho de vídeo** do alvo (ex.: um para o VDP do Genesis, outro para
o modo VDP do Master System se o alvo expõe ambos).

## 2. A decisão central: `pipeline_model`

```yaml
video:
  pipeline_model: tile_sprite_scanline | framebuffer_chunky | rasterizer_fixed | rasterizer_programmable
```

| `pipeline_model` | Semântica | Alvos | O que a API portátil expõe |
|---|---|---|---|
| `framebuffer_chunky` | a CPU escreve pixels linearmente; o "GPU" é a CPU | Atari 2600, C64, Lynx, ZX Spectrum | `mecha_fb_write`, `mecha_fb_flush`, orçamento de ciclos |
| `tile_sprite_scanline` | plano de tiles + OAM + paleta, composição por scanline | NES, SNES, Genesis, SMS, GBA, Neo Geo | `mecha_plane_*`, `mecha_sprite_*`, `mecha_palette_*` |
| `rasterizer_fixed` | triângulos/quads com estado fixo, sem shader de usuário | PS1, N64, Saturn, GameCube, PS2 | `mecha_mesh_*`, `mecha_state_*` (blend, depth, cull) |
| `rasterizer_programmable` | shaders, descriptors, passes | host, Xbox, 3DS, Switch | `mecha_pipeline_*`, `mecha_pass_*` |

**Regra dura:** o `pipeline_model` determina **quais funções da API portátil existem**. Um
jogo que chama `mecha_mesh_*` num alvo `tile_sprite_scanline` **não compila** (símbolo
ausente por gating de header), em vez de falhar em runtime.

## 3. Estrutura

```yaml
schema: mecha.gds/1
id: sega.genesis.vdp
target: sega.genesis          # FK para o .ads

video:      { ... }           # §3.1  pipeline, resolução, timing
color:      { ... }           # §3.2  modelo de cor e paleta
tiles:      { ... }           # §3.3  formato de tile (só tile_sprite_scanline)
planes:     [ ... ]           # §3.4  planos de fundo
sprites:    { ... }           # §3.5  hardware de sprites
vram:       { ... }           # §3.6  orçamento e layout
effects:    { ... }           # §3.7  efeitos suportados
absent:     [ ... ]           # §3.8  o que NÃO existe (obrigatório, não vazio)
limits:     [ ... ]           # §3.9  limites numéricos nomeados
```

### 3.1 `video`

| Campo | Tipo | Notas |
|---|---|---|
| `pipeline_model` | enum | §2 |
| `base_resolution` | `{width, height}` | resolução nativa |
| `resolutions` | list | modos alternativos |
| `scanlines_per_frame` | integer | 262 NTSC, 312 PAL |
| `refresh_hz` | number | **59.92**, não 60 |
| `overscan` | `{top, bottom, left, right}` | linhas/colunas não visíveis |
| `frames_max_lag` | integer | quantos frames o jogo pode atrasar |
| `interlace` | `none`\|`optional`\|`forced` | |

### 3.2 `color`

```yaml
color:
  model: indexed | rgb_direct
  palette:
    entries: 64                 # total no hardware
    simultaneous: 64            # quantas podem ser usadas no frame
    bits_per_channel: 3
    channel_order: BGR
    index_zero_is_transparent: true
    palettes_selectable: 4      # Genesis: 4 paletas de 16
  output:
    bits_per_pixel: 4
    dithering_available: false
  quantization:
    method: median_cut          # exigido do pipeline de assets
    gamma: 2.2
```

**Regra:** `model: indexed` obriga o pipeline de assets a produzir PNG indexado na paleta
do alvo antes de gerar tiles. Não há conversão em runtime.

### 3.3 `tiles` (obrigatório para `tile_sprite_scanline`)

| Campo | Tipo | Notas |
|---|---|---|
| `format` | enum | `planar` \| `chunky` \| `packed` |
| `bits_per_pixel` | integer | 1,2,4,8 |
| `plane_order` | list\<int\> | ordem dos bitplanes (0..3) |
| `interleaved` | boolean | bits de planos alternados por byte? |
| `native_size` | `{w,h}` | 8×8 ou 8×16 |
| `sizes_available` | list | Genesis: 8×8 … 32×32 (por sprite) |
| `flip_h` / `flip_v` | boolean | flip é grátis no HW? |
| `per_tile_flags` | list\<string\> | `priority`, `palette_select`, `collision_bit` |

### 3.4 `planes[]`

```yaml
planes:
  - id: background_a
    name: "Scroll A"
    max_size: {width_tiles: 64, height_tiles: 32}
    scroll: {hscroll_per_line: false, vscroll_per_scanline: false, hscroll_native: true}
    entry_bits: 16
    entry_layout:
      - { field: priority,   bits: 2 }
      - { field: palette,    bits: 2 }
      - { field: vflip,      bits: 1 }
      - { field: hflip,      bits: 1 }
      - { field: tile_index, bits: 10 }
    transform: [none, translate]        # sem rotação/escala
  - id: window
    max_size: {width_tiles: 64, height_tiles: 32}
    scroll: {hscroll_per_line: false}
    notes: "Plano de janela sobreposto, não rolável."
```

Regra: `entry_layout` deve somar exatamente `entry_bits`. A conformidade verifica.

### 3.5 `sprites`

| Campo | Tipo | Notas |
|---|---|---|
| `mode` | enum | `hardware_oam` \| `software` \| `none` |
| `max_per_frame` | integer | Genesis: 80 |
| `max_per_scanline` | integer | Genesis: 20 (ou 16 na prática) — **crítico** |
| `max_pixels_per_line` | integer\|null | saturação |
| `size_range` | `{min, max}` | em tiles |
| `attributes` | list\<string\> | `x, y, tile, palette, priority, hflip, vflip, width, height` |
| `position_encoding` | object | `{x_offset, y_offset, wraps}` — sprites "off-screen" |
| `per_line_overflow` | enum | `drop`, `flicker`, `undefined` |
| `collision` | enum | `hardware`, `software`, `none` |
| `oam_upload_cost_bytes` | integer | quanto custa subir a OAM por frame |

**`max_per_scanline` é a capability mais importante de um alvo de 16 bits**: define quantos
sprites o jogo pode empilhar na mesma linha vertical, e nenhuma API pode esconder isso.

### 3.6 `vram`

```yaml
vram:
  size_bytes: 65536
  addressable_bytes: 65536
  access: {cpu: word_only, dma: true, alignment_bytes: 2}
  layout:
    - { id: tile_area,   offset: 0x0000, size: 0xC000, kind: tiles }
    - { id: sprite_table, offset: 0xF000, size: 0x0280, kind: oam }
    - { id: hscroll_table, offset: 0xFC00, size: 0x0400, kind: table }
  allocation: static | dynamic | none
```

`allocation: static` ⇒ o `.gds` **fixa** o layout e o jogo só referencia `id`s. É o único
modo aceito em alvos `certified` de 8/16 bits.

### 3.7 `effects`

Vocabulário fechado (lista fechada; novo efeito = PR + ADR):

`hscroll_per_scanline`, `vscroll_per_scanline`, `window`, `shadow_highlight`,
`priority_blend`, `interlace`, `mosaic`, `color_math_add`, `color_math_sub`,
`alpha_blend`, `rotation_scaling`, `perspective_correction`, `fog`, `z_buffer`,
`palette_swap_per_frame`.

Cada efeito só pode ser usado se listado. A API expõe `mecha_has_effect(e)`, resolvido em
compile-time como constante.

### 3.8 `absent[]` (obrigatório)

Lista explícita do que o hardware **não** faz. Serve para: (a) documentação, (b) gating da
API, (c) impedir que a IA "invente" uma capability.

```yaml
absent:
  - rotation_scaling
  - alpha_blend
  - z_buffer
  - shader_user_code
  - framebuffer_readback
  - more_than_2_scroll_layers
```

**Regra:** todo campo `null` em `video`/`tiles`/`sprites` **deve** ter entrada
correspondente em `absent`. Verificado em build.

### 3.9 `limits[]`

Limites numéricos nomeados, consultáveis em compile-time:

```yaml
limits:
  - { id: sprites_per_line,      value: 20, unit: sprites, hard: true }
  - { id: vram_dma_per_frame,    value: 7168, unit: bytes, hard: false }
  - { id: palette_writes_per_scanline, value: 0, unit: writes, hard: true }
```

`hard: true` ⇒ o MECHA pode emitir erro de build se o jogo exceder uma estimativa estática.

## 4. Relação com `.ads`

| Informação | Onde vive | Por quê |
|---|---|---|
| Endereço base do VDP | `.ads` `memory.io_map` | é mapa de memória |
| Máximo de sprites por linha | `.gds` `sprites.max_per_scanline` | é capacidade gráfica |
| Tamanho da VRAM | `.gds` `vram.size_bytes` | orçamento gráfico (duplicado no `.ads` como `memory.regions.video_ram` — o build **exige igualdade**) |
| Clock da CPU de vídeo | `.ads` `cpu[role=dsp]` | é CPU |
| Resolução | `.gds` `video.base_resolution` | é vídeo |

## 5. Anti-padrões

| Anti-padrão | Por quê |
|---|---|
| `shader: "custom.frag"` num `.gds` retro | não existe; use `effects` |
| `absent: []` | viola a regra 3.8 |
| `max_sprites: 80` sem `max_per_scanline` | esconde a restrição real e o jogo quebra em gameplay denso |
| `vram.allocation: dynamic` em alvo 8/16 bits | fragmentação fatal; use layout estático |
| Resolução "dinâmica" | hardware não tem; use `resolutions[]` |
