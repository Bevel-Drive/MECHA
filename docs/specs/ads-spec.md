# Spec: `.ads` — Architectural Data Structure

Versão do schema: `mecha.ads/1` · Validador: `src/build/model.zig`

## 1. Propósito (normativo)

Um `.ads` é a **descrição completa e verificável** de um alvo de execução: o que a CPU faz,
onde a memória está, como o binário é construído, e como ele é empacotado. É a fonte única de
verdade para o `mecha-build`.

Um `.ads` **não** contém: layout gráfico (→ `.gds`), regras de jogo, código.

## 2. Regras gerais

1. Formato de serialização: **ZON** (*Zig Object Notation*, um subconjunto da gramática de
   Zig). Não há segundo formato: `.ads` e `.gds` são ZON e só ZON. Justificativa em
   `docs/adr/0008-formatos-e-stack-fechada.md`: ZON tem comentários, literais hexadecimais e
   parser na biblioteca padrão da mesma linguagem que faz o build — zero dependências.
   Exemplo mínimo válido:
   ```zig
   .{ .schema = "mecha.ads/1", .id = "vendor.family" }
   ```
2. Campos em `snake_case`. Identificadores (`id`) em `snake_case` com prefixo de vendor.
3. Unidades **sempre** no nome do campo: `_hz`, `_bytes`, `_cycles`, `_bits`, `_ns`.
4. Endereços em hexadecimal na forma `0x...`, com largura fixa do barramento de endereço.
5. `unknown` é proibido. Se não se sabe, o alvo é `draft` e o campo recebe `null` + issue.
6. Todo campo `null` é tratado como **não suportado**, nunca como zero.
7. Nenhum campo pode depender de ordem de leitura. O arquivo é um grafo, não um script.

## 3. Estrutura

```yaml
schema: mecha.ads/1
id: sega.genesis            # canônico: <vendor>.<family>[.<variant>]
status: draft | validated | bootable | playable | certified

meta:    { ... }            # §3.1  identidade e história
cpu:     [ ... ]            # §3.2  uma ou mais CPUs (main, sound, io)
memory:  { ... }            # §3.3  regiões, pilha, heap
bus:     { ... }            # §3.4  largura, wait states, DMA
toolchain: { ... }          # §3.5  família de compilador e ABI
boot:    { ... }            # §3.6  entry point, vector table, header
artifacts: { ... }          # §3.7  o que o build produz
constraints: [ ... ]        # §3.8  invariantes verificáveis
ral:     { ... }            # §3.9  módulo runtime associado
```

### 3.1 `meta`

| Campo | Tipo | Obrigatório | Notas |
|---|---|---|---|
| `display_name` | string | ✅ | `"Sega Mega Drive / Genesis"` |
| `vendor` | string | ✅ | `sega` |
| `family` | string | ✅ | `genesis` |
| `release_year` | integer | ✅ | |
| `generation` | integer | ✅ | 1–9, para agrupar |
| `discontinued_year` | integer\|null | ⬜ | |
| `variants` | list\<object\> | ⬜ | `{id, diff}` — diferenças regionais (NTSC/PAL) |
| `references` | list\<string\> | ✅ | ao menos 1 datasheet/schema de hardware |
| `license_note` | string\|null | ⬜ | SDKs/patentes relevantes |

### 3.2 `cpu[]`

Cada entrada é um **processador independente** no alvo.

| Campo | Tipo | Obrigatório | Notas |
|---|---|---|---|
| `id` | string | ✅ | `main`, `sound`, `io`, `cop1` |
| `role` | enum | ✅ | `main`, `sound`, `io`, `coprocessor`, `dsp` |
| `core` | string | ✅ | `<vendor>.<isa>`: `motorola.m68000` |
| `isa_profile` | string | ✅ | `68000`, `armv4t-thumb`, `r3000a`, `mos6502` |
| `clock_hz` | integer | ✅ | |
| `endianness` | enum | ✅ | `little` \| `big` \| `bi` |
| `address_bus_bits` | integer | ✅ | 24 no 68000 |
| `data_bus_bits` | integer | ✅ | 16 no 68000 |
| `native_word_bits` | integer | ✅ | 32 no 68000 (registradores), 16 no barramento |
| `registers` | object | ⬜ | `{general_purpose: 16, float: 0, vector: 0}` |
| `has_mmu` | boolean | ✅ | falso em todos os retro |
| `has_fpu` | boolean | ✅ | |
| `coprocessors` | list\<string\> | ⬜ | `["gte"]`, `["rsp","rdp"]` |
| `cycle_model` | enum | ✅ | `exact`, `approx`, `none` — o que a engine pode assumir |
| `isr_vectors` | integer | ⬜ | quantidade de vetores de interrupção |
| `notes` | string | ⬜ | ex.: "68000 não tem instructions para 32 bits de endereço" |

**Regra:** se `cycle_model: none`, nenhum subsistema do MECHA pode prometer timing
determinístico para esse alvo, e a capability `runtime.deterministic_timing` é `false`.

### 3.3 `memory`

```yaml
memory:
  address_space_bytes: 16777216        # 24 bits
  regions:
    - id: rom
      kind: cartridge_rom              # enum §3.3.1
      base: 0x000000
      size: 0x400000
      writable: false
      executable: true
      cacheable: false
    - id: ram
      kind: work_ram
      base: 0xFF0000
      size: 0x010000
      writable: true
      executable: true
      default_allocator: true          # no máximo uma região
  stack:
    region: ram
    size: 0x800
    grows: down
    alignment_bytes: 2
  heap:
    region: ram
    alignment_bytes: 2
    policy: first_fit | none
    reserved_from_stack: true          # heap e pilha crescem um contra o outro?
  io_map:
    - { id: vdp_control, base: 0xC00004, size: 0x04, access: write, notes: "palavra" }
    - { id: psg,         base: 0xC00011, size: 0x01, access: write }
```

#### 3.3.1 `kind` (enum fechado)

`cartridge_rom`, `work_ram`, `video_ram`, `audio_ram`, `save_ram`, `cd_rom`, `boot_rom`,
`io_registers`, `dma_buffer`, `scratchpad`, `external_bus`.

#### Regras de memória

1. Regiões **não podem se sobrepor**, exceto `io_registers` sobre uma região `external_bus`
   marcada com `allow_overlay: true`.
2. `heap.policy: none` ⇒ `mecha-core` não pode usar `mecha_alloc_*`; o build falha se o jogo
   chamar. Alvos de 8 bits quase sempre usam `none` + arena estática.
3. `stack.region` deve existir em `regions` com `writable: true`.
4. `video_ram` **nunca** é gerenciada pelo alocador genérico: quem aloca é o `.gds`
   (`vram.layout`), e o core só enxerga *slots* tipados.

### 3.4 `bus`

| Campo | Tipo | Notas |
|---|---|---|
| `word_size_bytes` | integer | granularidade de acesso (2 no 68000: acessos de byte ímpar são erro) |
| `max_transfer_bytes` | integer | maior transferência atômica do barramento |
| `wait_states` | object\|null | `{rom: 0, ram: 2}` — usado pelo modelo de ciclos |
| `dma_channels` | list\<object\> | `{id, source, dest, max_bytes, trigger, alignment_bytes}` |
| `coherency` | enum | `none`, `write_through`, `icache_flush_required` |

### 3.5 `toolchain`

```yaml
toolchain:
  family: gcc                    # gcc | clang | cc65 | sdcc | wla-dx | llvm-mos | 816-tcc
  target_triple: m68k-elf
  abi: mecha.m68k.bare.big_endian  # ABI BINÁRIA: fato da toolchain, verificado (não definido)
  source_abi: mecha.abi/1          # perfil MSL aplicado pelo build (docs/specs/abi-spec.md)
  assembler: gas                 # gas | ca65 | wla | nasm | nasm-like
  linker: gnu-ld
  c_standard: c99                # obrigatório c99; c11+ só se o alvo suportar
  freestanding: true
  flags:
    compile: ["-m68000", "-fno-common", "-fno-stack-protector", "-ffreestanding"]
    link: ["-nostdlib", "-Wl,--gc-sections"]
  linker_script: targets/genesis/link.ld
  startup_source: ral/genesis/startup.S
  provided_libraries: [libgcc]   # o que a toolchain deve prover
  requires_libraries: []         # o que o MECHA deve prover
  toolchain_source: https://github.com/...   # de onde vem, reprodutivelmente
  toolchain_version_pin: "13.2.0"
```

**Regras:**
1. `family` deve existir em `tools/toolchains/registry.zig`. Família nova = ADR.
2. `abi` é a ABI **binária** do alvo: um fato da toolchain que o MECHA apenas declara e a
   sonda de ABI verifica. O MECHA **não define** ABI binária — ver ADR 0001.
   `source_abi` é o perfil **MSL** (`docs/specs/abi-spec.md`), que o build aplica e o
   conformidade verifica por asserção estática. Os dois são conceitos distintos:
   `abi` muda por alvo; `source_abi` é o mesmo em todos os alvos (`mecha.abi/1`).
3. `flags` são *defaults*; `mecha-build` pode acrescentar, **nunca** remover.
4. `toolchain_version_pin` é obrigatório para alvos `certified` (reprodutibilidade).

### 3.6 `boot`

| Campo | Tipo | Notas |
|---|---|---|
| `entry_symbol` | string | `mecha_ral_entry` |
| `vector_table` | object\|null | `{region: rom, offset: 0x000000, entries: 256, format: "m68k-auto"}` |
| `header` | object\|null | `{kind, size_bytes, fields: [...]}` — checksum Nintendo, header Sega, etc. |
| `reset_behavior` | enum | `vector_fetch`, `entry_at_fixed_address`, `bios_handoff` |
| `bios_required` | boolean | PS1, Dreamcast, Saturn |
| `initial_stack_pointer` | integer\|string | número ou `"region:ram:end"` |

### 3.7 `artifacts`

```yaml
artifacts:
  - id: rom
    kind: binary
    format: raw
    path: build/{target}/{game}.bin
    extension: .bin
    endianness: big
    pad_to_alignment: 2
    pad_byte: 0xFF
    size_limits: { min: 0x200, max: 0x400000 }
  - { id: elf, kind: elf, path: build/{target}/{game}.elf }
  - { id: map, kind: map, path: build/{target}/{game}.map }
```

`kind` enum: `binary`, `elf`, `map`, `symbols`, `iso`, `cue_bin`, `dol`, `xex`, `cia`, `nro`.

### 3.8 `constraints[]`

Invariantes verificáveis **em build ou em conformidade**. Formato:

```yaml
constraints:
  - id: rom_even_length
    description: "Tamanho do ROM deve ser par (barramento de 16 bits)."
    check: artifact_size_multiple_of
    args: { artifact: rom, multiple_of: 2 }
    enforced_at: build
  - id: vector_table_at_zero
    description: "Reset vector em 0x000000."
    check: region_starts_at
    args: { region: rom, base: 0x000000 }
    enforced_at: build
  - id: sprites_per_line_limit
    description: "O VDP avalia no máximo 20 sprites por scanline."
    check: declared_in_gds
    args: { gds_field: video.sprites.max_per_scanline, max: 20 }
    enforced_at: conformance
```

`check` é um **vocabulário fechado** implementado em `src/build/constraints.zig`. Novo check
= PR com teste; não existe check arbitrário em texto livre.

### 3.9 `ral`

```yaml
ral:
  module: mecha_ral_genesis
  sources: [targets/genesis/ral/*.c, targets/genesis/ral/*.S]
  requires_capabilities: [video.planes >= 2, audio.psg, input.gamepad_3btn]
  provides_capabilities: [runtime.vblank_irq, runtime.dma]
```

## 4. Ciclo de vida de um `.ads`

```
draft ──(schema+constraints)──► validated ──(boota 1 pixel)──► bootable
   ▲                                                              │
   │                                                    (demo de referência)
   └────────────────(regressão)────────────────────────────── playable
                                                                  │
                                                          (conformidade nível 3)
                                                                  ▼
                                                              certified
```

`draft` pode ter campos `null`. Qualquer outro estado exige campos completos e
`toolchain_version_pin`.

## 5. Versionamento

- `schema: mecha.ads/1` — mudança incompatível ⇒ `/2` + script de migração em `tools/migrate/`.
- Campos novos opcionais dentro de `/1` são permitidos sem bump.
- Remoção ou mudança de semântica **sempre** bumpa a versão.

## 6. Anti-padrões (falha de review)

| Anti-padrão | Por quê |
|---|---|
| `extra: {...}` com flags de compilador soltas | mata a portabilidade; flags vão em `toolchain.flags` tipado |
| `speed: "fast"` | unidade ausente; use `clock_hz` |
| região de memória sem `kind` | impossibilita política de alocação |
| `#ifdef` citado no `.ads` | o `.ads` descreve hardware, não código |
| Duplicar um `.ads` para variante regional | use `meta.variants` |
