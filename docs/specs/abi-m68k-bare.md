# Spec: ABI binária do alvo Sega Genesis — `mecha.m68k.bare.big_endian`

**Status:** declarada, não definida · **Autoridade final:** sonda de ABI (`abi-probe.md`)
**Escopo:** 68000, `-m68000`, bare-metal, toolchain `m68k-elf-gcc` (família GCC / SGDK)

---

## 0. O que este documento é e o que ele não é

Este é o **caminho (1)** definido na auditoria: o MECHA **declara** a ABI que a toolchain já
usa, e **verifica** por sonda. Ele **não** define uma nova convenção de chamada — isso seria
escrever um backend de compilador e está fora de escopo por ADR 0001.

Cada afirmação abaixo carrega um **nível de confiança**:

| Marca | Significado |
|---|---|
| ✅ | Confirmado por padrão público (documentação do GCC/m68k SysV). Baixo risco. |
| 🧪 | **Provisório.** A sonda de ABI é a autoridade. Se divergir, vale a sonda e este doc é corrigido. |
| ❓ | Desconhecido. Não implementar nada que dependa disso sem medir antes. |

Regra de ouro: **nenhum código portátil pode depender de uma afirmação 🧪 ou ❓.**

---

## 1. Modelo de dados (✅)

| Tipo | Bytes | Alinhamento | Observação |
|---|---|---|---|
| `char`, `uint8_t`, `bool` | 1 | 1 | `char` é 8 bits (MSL R1) |
| `short`, `int16_t` | 2 | 2 | |
| `int` | 4 | 2 | 🧪 GCC m68k usa `int` de 32 bits por padrão; `-mshort` muda para 16 |
| `long`, `int32_t` | 4 | 2 | |
| `long long`, `int64_t` | 8 | 2 | depende de `libgcc` para multiplicação/divisão |
| ponteiro | 4 | 2 | dos quais 24 bits são endereçáveis |
| `size_t` | 4 | 2 | |
| `float`, `double` | — | — | **não existem**: sem FPU, `has_fpu: false` |

**Consequências imediatas (MSL):**
- `mecha_size_t` = `uint32_t` (cabe 4 MiB de ROM + 64 KiB de RAM).
- `int` **nunca** aparece em header público (R3). Use `int32_t`/`int16_t`.
- `long long` só com `MECHA_ABI_HAS_INT64` e ciente de que cada divisão chama `__divdi3`.

## 2. Ordem de bytes (✅)

Big-endian em tudo: ROM, RAM, VRAM, registradores, SRAM. Um `uint16_t` `0x0102` em memória
é `01 02`.

Isso **obriga** o uso de `mecha_load_be16/32` (MSL R5) em qualquer dado que atravesse alvo.
Um save escrito no host (little-endian) e lido no Genesis sai corrompido — é o bug de
portabilidade mais comum do projeto.

## 3. Convenção de chamada (🧪)

> Todo este bloco é **provisório**. Ele descreve a ABI SysV m68k herdada pelo GCC, mas o
> MECHA não depende dela para funcionar — o código portátil usa o compilador como caixa
> preta. Este bloco existe para (a) debug e (b) interoperabilidade com objetos de terceiros.

| Aspecto | Declarado (provisório) |
|---|---|
| Argumentos inteiros | `d0`, `d1` |
| Argumentos ponteiro | `a0`, `a1` |
| Argumentos excedentes | na pilha, em ordem, alinhados a 2 |
| Retorno inteiro | `d0` |
| Retorno ponteiro | `a0` |
| Retorno struct > 8 bytes | 🧪 memória do chamador, ponteiro oculto |
| Registradores voláteis (caller-saved) | `d0`, `d1`, `a0`, `a1` |
| Registradores preservados | `d2`–`d7`, `a2`–`a7` |
| Varargs | 🧪 tudo promovido a `int` (32 bits), na pilha |

**O que o MECHA faz com isso:** nada. `src/core` e o jogo **não** dependem de registro
nenhum. A RAL é uma struct de ponteiros de função tipados; o compilador resolve a chamada.
O bloco acima só importa no estágio 2 (`sdk_compat_probe`).

## 4. Pilha (✅ declarado, 🧪 alinhamento)

| Aspecto | Valor |
|---|---|
| Registrador de pilha | `a7` |
| Direção de crescimento | para baixo |
| Alinhamento exigido | 2 bytes |
| Frame pointer | `a6` (com `-fomit-frame-pointer` no perfil `release`, não existe) |
| Tamanho no `.ads` | `0x1000` (4 KiB) de 64 KiB de RAM |
| Red zone | não existe |

**Restrição dura:** 4 KiB de pilha é o orçamento **total**. Nada de recursão, nada de VLA,
nada de buffer grande em stack. `mecha-core` não usa recursão (ADR de estilo, `coding-style-c.md` §1).

O alinhamento de 2 bytes é a razão de MSL R10 existir: um acesso de `long` em endereço ímpar
no 68000 não é lentidão, é **Address Error** — exceção de CPU, tela preta.

## 5. Layout de struct (✅)

- Ordem de campos do maior para o menor (`coding-style-c.md` §7).
- Padding: o mínimo para satisfazer alinhamento 2.
- Sem bitfields (MSL R6): ordem de alocação é definida pela implementação e GCC/SDCC divergem.
- Sem `#pragma pack` fora de parsing de arquivo (R7).

Verificação: `sizeof(mecha_sprite_cmd) == 20` e
`offsetof(mecha_sprite_cmd, priority) == 17` (ambos em `targets/genesis/conform/expected.zon`).

## 6. `libgcc` (✅ — consequência operacional)

O MECHA usa `-nostdlib`. Isso não remove `libgcc`: a toolchain ainda linka `libgcc` para
operações que a CPU não faz:

| Operação | Símbolo | Custo |
|---|---|---|
| divisão 32 bits | `__divsi3` / `__udivsi3` | centenas de ciclos, software |
| divisão 64 bits | `__divdi3` | pior ainda |
| multiplicação 32 bits | `__mulsi3` (68000 não tem `muls.l`) | software |

**Regra de gameplay:** divisão em loop quente é proibida. Use tabelas, deslocamentos ou
ponto fixo com multiplicação. `bus.wait_states` e `cpu.cycle_model: approx` no `.ads` não
capturam isso — está registrado aqui porque é a armadilha nº 1 de performance no Genesis.

## 7. Interoperabilidade com SGDK (❓ — estágio 2)

O SGDK distribui **objetos pré-compilados**. Linká-los com `mecha-core` compilado pelo MECHA
só funciona se as flags de ABI casarem:

- `-m68000` (não `-m68020`)
- `-fno-common`
- **sem** `-mshort` (o SGDK usa `int` de 32 bits)
- mesma `m68k-elf-gcc` major version

Isso **não** é verificado pela sonda v1. É o que o `sdk_compat_probe` faz (`abi-probe.md` §9).
Até existir, a claim "MECHA conversa com SGDK" é `❓` e deve ser tratada como não verificada.

## 8. O que o código portátil não pode assumir

| Não assuma | Use |
|---|---|
| `int` tem 32 bits | `int32_t` |
| acesso de 32 bits em endereço par é seguro | alinhe a 2 e documente |
| `struct` não tem padding | `MECHA_ABI_STATIC_ASSERT(offsetof(...))` |
| `long long` é rápido | evite em caminho quente |
| ordem de bytes nativa | `mecha_load_be32` |
| divisão é barata | tabela/deslocamento |
| ponteiro é 32 bits de endereço válido | 24 bits endereçáveis; o resto é espelho no 68000 |

## 9. Verificação

```sh
# 1. compilar a sonda (quando o ral/genesis existir)
mecha conform abi --target genesis --transport sram

# 2. rodar no emulador e fazer dump do .srm
# 3. comparar
./zig-out/bin/mecha-conform-compare build/genesis/conform/abi_report.bin \
                                    targets/genesis/conform/expected.zon
```

Enquanto `m68k-elf-gcc` não estiver disponível, este documento é **`draft`**: os valores
✅ são herdados de padrão público, e tudo que é 🧪 permanece provisório. É por isso que o
`.ads` do Genesis está em `validated` e não em `bootable`.

## 10. Referências

- *System V Application Binary Interface — Motorola 68000 Family* (Motorola, 1990)
- GCC m68k options: `-m68000`, `-mshort`, `-mrtd`
- `docs/specs/abi-spec.md` — as 14 regras que o MECHA de fato exige
- `docs/specs/abi-probe.md` — como cada afirmação 🧪 é medida
