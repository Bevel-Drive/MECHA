# Spec: Sonda de ABI (prova executável do `.ads`)

Implementação: `tests/conformance/common/mecha_abi_probe.{h,c}` ·
Comparador: `tools/conform_compare.py` · Norma relacionada: `docs/specs/abi-spec.md`

---

## 1. Por que existe

Um `.ads` afirma: "nesta arquitetura, `int` tem 4 bytes, a pilha cresce para baixo, o
alinhamento de palavra é 2". Essas afirmações são a base de **todo** o código portátil. Se
uma estiver errada, o sintoma aparece meses depois como "o áudio estala só na revisão 2 do
hardware".

A sonda de ABI é o equivalente ao `mame -verifyroms`: transforma a declaração em **medição**.

```
.ads declara  →  sonda mede  →  comparador julga  →  alvo sobe ou cai de estado
```

## 2. O que a sonda prova — e o que não prova

| Prova | Não prova |
|---|---|
| `sizeof`/`offsetof` observados batem com a MSL | que a convenção de chamada é compatível com objeto de terceiro |
| A ordem de bytes em memória é a declarada | que o timing declarado é real (isso é `conformance` nível 3) |
| Struct por valor atravessa fronteira de unidade de tradução | que o alvo tem FPU conforme a norma IEEE-754 |
| O compilador é **auto-consistente** | que o hardware tem o mapa de memória do `.ads` (isso é teste de região) |

**Limite honesto, estágio 2:** a sonda prova auto-consistência da toolchain. Ela **não**
prova linkagem com objetos pré-compilados de terceiros (SGDK, libgcc, PSn00bSDK). Para isso
existe o `sdk_compat_probe` — um teste que chama uma função real do SDK e verifica o
resultado. Ver §9.

## 3. O relatório

`struct mecha_abi_report`, 40 bytes, `MECHA_ABI_PROBE_BYTES`. Ver o header para a definição.

| Campo | O que prova | Regra MSL |
|---|---|---|
| `magic`, `report_version`, `checksum` | o transporte não corrompeu | — |
| `target_id_hash` | o binário que rodou é o do alvo esperado (FNV-1a de `MECHA_TARGET_ID`) | — |
| `char_bits` | `char` = 8 bits | R1 |
| `short/int/long/long_long_bytes` | larguras exatas não foram presumidas | R3 |
| `ptr_bytes`, `size_t_bytes`, `mecha_size_t_bytes` | `mecha_size_t` é o tipo certo para o maior região do `.ads` | R4 |
| `endian_little` | **medido** escrevendo `0x0102` em memória, nunca declarado | R5 |
| `max_align` | o build gerou o alinhamento certo | R10 |
| `fn_ptr_bytes` | ponteiro de função cabe em ponteiro de dados | R11 |
| `has_fpu` | `float` é permitido ou não | R12 |
| `sizeof_sprite_cmd`, `offsetof_sprite_cmd_priority` | a struct do contrato da RAL não tem padding inesperado | R7 |
| `sizeof_probe_vec2`, `offsetof_probe_vec2_y` | layout de struct pequena | R7 |
| `by_value_call_result` | struct de 6 bytes atravessa TU por valor e volta com soma 6 | R8 |

### 3.3 Por que `mecha_abi_probe_extern.c` existe

Se `mecha_abi_probe_sum_triple()` estivesse no mesmo arquivo, o compilador poderia inline
e o teste não provaria nada sobre o ABI de chamada. Em unidade de tradução separada, o
símbolo atravessa o linker: se as duas TUs discordassem sobre passar struct de 6 bytes por
valor, a soma voltaria diferente de 6.

## 4. Transporte (por alvo)

O Genesis não tem `stdout`. O `host` tem. A sonda é portátil; o **transporte** é do alvo.

| Alvo | Transporte | Como o runner lê |
|---|---|---|
| `mecha.host` | arquivo `build/host/conform/abi_report.bin` | direto |
| `sega.genesis` | SRAM do cartucho em `0x200000`, marcador `0x4D454348` em `0x200040` | dump `.srm` do emulador |
| `nintendo.gba` (futuro) | SRAM em `0x0E000000` | dump `.sav` |
| `sony.playstation` (futuro) | gdb stub do emulador | `x/40xb` |
| alvo sem armazenamento | padrão na tela (bits) + foto do framebuffer | OCR/inspector |

**Regra:** o transporte é escrito em `targets/<alvo>/conform/abi_probe.c` e **não** pode
alterar o relatório. Ele só copia bytes e sinaliza conclusão. Um transporte que "ajusta" o
relatório é considerado fraude de conformidade.

O marcador existe para o runner distinguir "a sonda rodou até o fim" de "a SRAM está com
lixo de boot".

## 5. `expected.json`

```jsonc
{
  "target": "sega.genesis",
  "report_version": 1,
  "declared_by": "docs/specs/abi-m68k-bare.md",   // a fonte da verdade declarada
  "measured_with": { "toolchain": "m68k-elf-gcc", "version": "13.2.0" },
  "fields": {
    "int_bytes": 4,
    "max_align": { "any_of": [2] },               // forma expandida
    "...": "..."
  },
  "not_measured": { "stack_align": "medicao indireta nao confiavel; §6" },
  "tolerance": {}
}
```

Regras:

1. `expected.json` é **declarado a partir da spec**, nunca copiado da saída da sonda. Copiar
   a saída torna o teste tautológico (`ai-workflow.md` trava 3).
2. `any_of` só é legítimo para diferenças reais de plataforma (LP64 vs. LLP64 no host).
   Usar `any_of` para encobrir ignorância é proibido em review.
3. `declared_by` é obrigatório e aponta para o documento que afirma os valores.
4. `measured_with` registra toolchain e versão; mudou a toolchain, revalide.

## 6. Limitações conhecidas (v1)

| Não medido | Por quê | Mitigação |
|---|---|---|
| `stack_align` | não há forma portátil confiável de medir alinhamento de pilha em freestanding | declarado no `.ads`, verificado no `sdk_compat_probe` |
| Convenção de chamada completa | exigiria asm específico por alvo | estágio 2 (`sdk_compat_probe`) |
| Semântica de `volatile` em MMIO | exige hardware | `conformance` nível 2 (teste de IO map) |
| `long long` funcional | pode existir como tipo e falhar no software divide | teste de `__divdi3` no estágio 2 |

## 7. Divergência: o que fazer

```
sonda mediu ≠ expected.json
│
├─ 1. A toolchain mudou? → atualizar measured_with, revalidar, subir pin no .ads
├─ 2. O .ads está errado? → corrigir o .ads, NUNCA o expected.json para "bater"
├─ 3. Compilou com flags erradas? → verificar ToolchainPlan (`--explain`)
└─ 4. O alvo tem duas ABIs (ex.: -mshort)? → registrar como variant, não como tolerância
```

**Proibido:** ajustar `expected.json` para o teste passar. Isso é o mesmo que apagar o
detector de fumaça porque ele apitou.

## 8. Na CI

```sh
mecha conform abi --target host        # ou, hoje:
python3 tools/conform_compare.py build/host/conform/abi_report.bin \
                                  targets/host/conform/expected.json
```

Falha = alvo cai para `draft` e o PR é bloqueado. Nenhum alvo é `certified` sem sonda verde
(`abi-spec.md` §5).

## 9. Estágio 2 — `sdk_compat_probe` (backlog)

O que a sonda v1 não cobre e que **realmente** quebra na prática: linkar `mecha-core`
compilado com as mesmas flags contra uma biblioteca pré-compilada do SDK.

```
targets/genesis/conform/sdk_compat_probe.c
  - chama uma função real do SGDK (ex.: paleta ou upload de tile)
  - verifica o efeito observável
  - falha se o ABI de linkagem divergir
```

Sem isso, "declarar a ABI do SGDK" é uma promessa não verificada. Com isso, é engenharia.
Registrado em `ROADMAP.md` Fase 3.

## 10. Checklist: sonda para um alvo novo

1. [ ] `targets/<alvo>/generated/mecha_caps.h` existe e o build o gera.
2. [ ] Copiar `tests/conformance/host/abi_probe_host.c` como base do transporte.
3. [ ] Escolher o transporte (§4) e documentá-lo no `README.md` do alvo.
4. [ ] Declarar `expected.json` a partir de `docs/specs/abi-<isa>-bare.md` (criar a spec se
       não existir — é o passo que ninguém quer fazer e todos precisam).
5. [ ] Rodar no emulador e capturar o relatório.
6. [ ] Divergência ⇒ §7, nesta ordem.
7. [ ] Atualizar `targets/STATUS.md`.
