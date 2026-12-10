# Spec: ABI — `mecha.abi/1` (MECHA Source-Level ABI)

Idioma: C99 freestanding · Verificado por: `tests/unit/mecha_abi_contract.c` + probe por alvo

---

## 1. A pergunta certa

"Traduzir `.ads`/`.gds` para uma ABI unificada" precisa ser desmontada em duas coisas
diferentes, porque uma é possível e a outra não:

| | O que é | Dá para unificar? |
|---|---|---|
| **ABI binária** | atribuição de registradores, layout de stack frame, ordem de argumentos, name mangling, retorno de struct, varargs | **Não.** É ditada pela toolchain e pela CPU. Definir a sua = escrever um backend (ADR 0001). |
| **ABI de fonte** (MSL) | tipos com largura garantida, regras de layout, semântica de endianness, alinhamento mínimo, proibições de linguagem | **Sim.** É a única camada que o MECHA pode e deve normatizar. |

O `.ads` **não gera** ABI. O `.ads` **seleciona** uma toolchain (cuja ABI binária é um fato)
e **declara** qual perfil MSL é válido. A verificação é por conformidade, não por decreto.

```
.ads toolchain.family/target_triple  →  ABI binária (fato da toolchain, verificada)
.ads toolchain.source_abi            →  mecha.abi/1  (norma do MECHA, aplicada pelo build)
.gds                                →  não afeta ABI; afeta capabilities
```

---

## 2. Fatos gerados (não escritos à mão)

`zig build caps` gera `build/<family>/generated/mecha_caps.h` a partir do `.ads` e do
`.gds`. A MSL é escrita em cima dele. Implementação: `src/build/emit/caps.zig`.

**Derivação, não invenção.** Cada macro vem de um campo:

- alinhamento, varargs e `long long` vêm de `src/build/abi_facts.zig`, indexado por
  `toolchain.abi`. ABI desconhecida **falha o build** — não existe default silencioso.
- `MECHA_ABI_SIZE_T_BITS` vem da maior `memory.regions[].size` (MSL R4).
- `MECHA_ABI_PTR_BITS` vem de `cpu.address_bus_bits`, arredondado para 16/32/64.
- o resto (endianness, FPU, heap, alvo) vem diretamente do `.ads`.

Editar `mecha_caps.h` à mão é proibido (`AGENTS.md` §11): ele é artefato em `build/`.
A única cópia versionada é `tests/golden/caps/*.h`, usada para provar que a emissão não
mudou por acidente.

| Macro | Origem | Exemplo host | Exemplo genesis |
|---|---|---|---|
| `MECHA_ABI_CHAR_BIT` | assert da toolchain | 8 | 8 |
| `MECHA_ABI_SIZE_T_BITS` | maior `memory.regions[].size` (MSL R4) | 64 | 32 |
| `MECHA_ABI_PTR_BITS` | `.ads` `cpu.address_bus_bits` arredondado | 64 | 32 |
| `MECHA_ABI_MAX_ALIGN` | `abi_facts.zig` (por `toolchain.abi`) | 16 | 2 |
| `MECHA_ABI_STACK_ALIGN` | `abi_facts.zig` (por `toolchain.abi`) | 16 | 2 |
| `MECHA_ABI_ENDIAN_LITTLE` | `.ads` `cpu.endianness` | 1 | 0 |
| `MECHA_ABI_HAS_FPU_IEEE754` | `.ads` `cpu.has_fpu` | 1 | 0 |
| `MECHA_ABI_HAS_INT64` | `abi_facts.zig` | 1 | 1 |
| `MECHA_ABI_HAS_HEAP` | `.ads` `memory.heap.policy != none` | 1 | 0 |
| `MECHA_ABI_FUNCTION_POINTER_IS_DATA_POINTER` | `abi_facts.zig` | 1 | 1 |
| `MECHA_ABI_SUPPORTS_VARARGS` | `abi_facts.zig` | 1 | 1 |
| `MECHA_TARGET_ID` (sem prefixo ABI) | `.ads` `id` | `"mecha.host"` | `"sega.genesis"` |

---

## 3. As 14 regras da MSL (normativas)

### R1 — `char` tem 8 bits, sempre
`MECHA_ABI_CHAR_BIT == 8` é pré-requisito de alvo. Um DSP com `char` de 16 bits é rejeitado
no `validate`, não suportado com `#ifdef`.

### R2 — Complemento de dois, sem exceção
Todos os alvos MECHA usam representação em complemento de dois para inteiros com sinal.
Se um alvo não usar, é `draft` até haver conversão explícita documentada.

### R3 — Nenhum tipo de largura implícita na API pública
Proibidos em `src/core/include/mecha/*.h`: `int`, `long`, `short`, `unsigned`, `char` (cru),
`float`, `double`, `size_t`, `ptrdiff_t`.
Permitidos: `uint8_t/16_t/32_t`, `int8_t/16_t/32_t`, `bool`, `mecha_size_t`, `mecha_rgb8`, etc.

Justificativa: no 68000, `int` é 16 bits; no ARM, 32. Um `int` em struct de save migra entre
alvos e corrompe o arquivo.

### R4 — `mecha_size_t` é gerado, não presumido

```c
/* mecha_abi.h — resolvido por MECHA_ABI_SIZE_T_BITS */
#if MECHA_ABI_SIZE_T_BITS == 16
  typedef uint16_t mecha_size_t;
#elif MECHA_ABI_SIZE_T_BITS == 32
  typedef uint32_t mecha_size_t;
#else
  typedef uint64_t mecha_size_t;
#endif
```

`mecha_size_t` deve caber a **maior região de memória** do `.ads`, não o `size_t` do host.

### R5 — Endianness nunca é implícita
Toda leitura/escrita de dado multi-byte que atravessa alvo (save, asset, rede, VRAM) usa
`mecha_load_be16/32` / `mecha_store_be16/32` (ou `_le_*`). Nunca cast de ponteiro, nunca
`union`. O Genesis é big-endian; GBA é little; um save escrito em um e lido no outro é bug.

### R6 — Sem bitfields
`uint8_t x : 3` tem ordem de alocação definida pela implementação (e o GCC e o SDCC divergem).
Estruturas de registro de hardware usam máscaras e deslocamentos explícitos.

### R7 — Padding explícito
Nenhuma struct pública depende de padding do compilador. Campos ordenados do maior para o
menor, e `MECHA_ABI_STATIC_ASSERT(offsetof(t, campo) == N, ...)` para cada campo que importa.
`MECHA_ABI_PACKED` só em parsing de arquivo, nunca em struct usada por valor.

### R8 — Struct por valor só até 8 bytes
Passar struct por valor entre módulos tem ABI diferente em cada alvo (m68k: na stack; ARM:
em registradores). Acima de 8 bytes, **sempre** por ponteiro `const T *`.
Por isso `mecha_sprite_cmd` (20 bytes no host) e `mecha_audio_cmd` são **sempre** passadas
por ponteiro `const T *` na RAL. O build rejeita qualquer função pública que receba
struct acima de 8 bytes por valor.

### R9 — Nenhum varargs no core
`mecha_log(fmt, ...)` não existe. Existe `mecha_debug_write(const char *text, uint16_t len)`.
Varargs exige `<stdarg.h>` e um ABI de chamada variádica que o cc65 não suporta bem, e
consome stack que não temos.

### R10 — Alinhamento declarado
`MECHA_ABI_ALIGNAS(n)` para todo buffer que o hardware acessa por palavra. O valor vem de
`MECHA_ABI_MAX_ALIGN`; se `n > MAX_ALIGN`, o build falha. Em 68000, um acesso de palavra em
endereço ímpar é *Address Error* — não é bug de performance, é exceção.

### R11 — Ponteiro de função pode não ser ponteiro de dados
Em alvos com bancos (6502, Z80 com paginação), `void (*)(void)` não cabe em `void *`.
Regra: **nunca** converter função em `void *` nem vice-versa. Tabelas de dispatch usam
structs de ponteiros tipados.

### R12 — Sem `double`, e `float` só com FPU IEEE-754
`MECHA_ABI_HAS_FPU_IEEE754 == 0` ⇒ `float` proibido no código portátil, e `mecha_vec3_t`
usa ponto fixo (`mecha_fix16_t`). Atenção: o VU0 do PS2 **não** é IEEE-754 — mesmo tendo FPU,
o alvo declara `has_fpu: true` e `ieee754: false`, e a MSL trata como sem FPU.

### R13 — Stack e heap declarados, nunca presumidos
`MECHA_ABI_STACK_ALIGN` e `MECHA_ABI_HAS_HEAP` vêm do `.ads`. `mecha_alloc` só existe se
`MECHA_ABI_HAS_HEAP == 1`; caso contrário é `#error` com o caminho do campo.

### R14 — `volatile` é contrato de hardware, não de compilador
Acesso a registrador mapeado em memória vive **só** em `src/ral/<alvo>/`, com `volatile`
e largura exata. O core nunca declara `volatile`. `mecha_ral_t` é `const` — os ponteiros de
função não são voláteis, seus efeitos são externos.

---

## 4. O que cada alvo faz de diferente (e a MSL absorve)

| Diferença real | Alvo A | Alvo B | Como a MSL absorve |
|---|---|---|---|
| Endianness | Genesis: big | GBA: little | R5: helpers obrigatórios |
| `int` nativo | 68000: 16 bits | ARM: 32 bits | R3: larguras exatas |
| Divisão inteira | 68000: software lento | ARM: instrução | Capability `math.fast_div` |
| Struct por valor | m68k: stack | ARM: r0–r3 | R8: ponteiro acima de 8 B |
| Alinhamento de palavra | 68000: 2 B obrigatório | ARM: 4 B obrigatório | R10 + `MAX_ALIGN` |
| Ponteiro de função | ARM: 32 bits plano | 6502: banco + offset | R11 |
| Varargs | ok | cc65: frágil | R9: proibido |
| FPU | não tem | IEEE-754 | R12 |
| Heap | `policy: none` (Genesis) | `first_fit` | R13 |
| `size_t` | 32 | 16 (6502) | R4 |

**O que a MSL não unifica, e está tudo bem:** a instrução que o compilador escolhe, o
número de ciclos, o layout da stack frame, o custo de divisão. Isso é otimização por alvo,
e o MECHA só exige que seja **medido** (`cycle_model` no `.ads`) para o jogo poder decidir.

---

## 5. Sonda de ABI (obrigatória por alvo)

Cada RAL inclui `conform/abi_probe.c`, que imprime (ou codifica em RAM) os fatos medidos:

```c
struct abi_probe_report {
  uint8_t  char_bits;
  uint8_t  size_t_bits;
  uint8_t  ptr_bits;
  uint8_t  max_align;
  uint8_t  stack_align;
  uint8_t  endian_little;
  uint8_t  has_int64;
  uint8_t  fn_ptr_is_data_ptr;
  uint16_t sizeof_sprite_cmd;
  uint16_t offsetof_sprite_cmd_priority;
  uint16_t sizeof_abi_report;
};
```

A conformidade compara com `expected.zon`. Divergência ⇒ o `.ads` está mentindo ⇒ alvo cai
para `draft`. **Nenhum alvo é `certified` sem sonda de ABI verde.**

---

## 6. Onde a MSL termina

```
[ código do jogo ]      usa API portátil      ← MSL se aplica integralmente
[ mecha-core ]          usa API portátil      ← MSL se aplica integralmente
[ mecha_ral_t ]         fronteira             ← MSL se aplica ao TIPO da struct
[ ral/<alvo>/*.c ]      usa ABI da toolchain   ← MSL NÃO se aplica; ABI binária manda
[ startup.S, link.ld ]  hardware puro         ← MSL não se aplica
```

Ou seja: **a MSL governa tudo que é portátil, e nada que é específico.** A fronteira é a
struct `mecha_ral_t` — que é, por construção, um conjunto de ponteiros de função tipados,
respeitando R11.

---

## 7. Anti-padrões (falha de review)

| Anti-padrão | Por quê |
|---|---|
| `typedef struct { int x; } v2;` | `int` muda de largura entre alvos (R3) |
| `*(uint32_t*)buf` para ler asset | quebra em alvo big-endian e desalinhado (R5, R10) |
| `if (sizeof(void*) == 4)` no core | decisão de build, não de runtime (`MECHA_ABI_PTR_BITS`) |
| `union { float f; uint32_t u; }` | type punning é UB; e não há `float` em metade dos alvos |
| `memcpy` de struct entre alvos | padding (R7) |
| `#pragma pack(1)` em struct de API | R7: só parsing |
| função com `...` | R9 |
| `float` em `mecha_vec3_t` | R12: use `mecha_fix16_t` |

---

## 8. Versionamento

`mecha.abi/1` é referenciado por `toolchain.source_abi` no `.ads`. Mudança de regra que
quebre código existente ⇒ `mecha.abi/2` + migração + ADR. Adicionar uma regra **nova** que
não quebre código é permitido em `/1` somente se ela entrar como aviso por um release.
