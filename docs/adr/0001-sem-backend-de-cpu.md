# ADR 0001 — Não escrever backend de CPU

**Status:** aceito · **Specs afetadas:** `ads-spec.md` §3.5

## Contexto
O conceito original era ter LLVM (ou codegen próprio) gerando código para todas as
arquiteturas. O levantamento de cobertura mostra: LLVM cobre ~60% dos alvos de interesse e
**0%** de 8 bits (6502, Z80, 65816) em produção. SH-4 foi removido do LLVM. O backend M68k
é recente e sem ABI bare-metal validada.

Escrever um backend de CPU utilizável custa, por arquitetura, de 1 a 5 pessoas-ano, mais
manutenção perpétua de otimizador, register allocator e conformidade com ABI. Um framework
de jogos não tem orçamento para isso nem como diferencial.

## Decisão
Nós **nunca** emitiremos código de máquina. `mecha-build` delega codegen a famílias de
toolchain externas (`gcc`, `clang`, `cc65`, `sdcc`, `wla-dx`, `llvm-mos`, `816-tcc`),
declaradas em `toolchain.family` no `.ads` e registradas em `tools/toolchains/registry.zig`.

## Consequências
### Positivas
- Custo de novo alvo cai de anos para semanas.
- Herdamos otimização, debug info e correção de toolchains maduras.
- O diferencial do projeto fica onde ele é real: contrato de dados + RAL + conformidade.

### Negativas
- Dependemos de binários externos e de seus bugs; a reprodutibilidade exige pin de versão.
- Alvos sem toolchain C utilizável (Atari 2600) ficam fora até surgir uma.
- Não controlamos quality-of-codegen; jogos pesados dependem do GCC, não do MECHA.

## Alternativas consideradas
| Alternativa | Motivo da rejeição |
|---|---|
| Backend LLVM próprio por arquitetura | anos por alvo, fora de escopo |
| Codegen próprio a partir de IR | reimplementar 50 anos de compiladores |
| Transpilação para asm específico | só viável para alvos triviais e vira armadilha |

## Critério de revisão
Se uma toolchain C99 freestanding aparecer para 65816 com ABI estável, o alvo SNES sai de
`draft`. Se o LLVM ganhar backend 6502 upstream estável, `llvm-mos` deixa de ser necessário.
