# ADR 0004 — Zig como orquestrador de build, host-only

**Status:** aceito · **Specs afetadas:** `coding-style-zig.md`. `ads-spec.md` §3.5

## Contexto
Precisamos: validar `.ads`/`.gds`, resolver dados em plano tipado, invocar toolchains
arbitrárias com flags derivadas de dados, empacotar binários, e testar código C. As opções
usuais são CMake + Python, ou um Makefile + shell. Ambos tornam o build um programa
implícito em linguagem sem tipos.

Zig oferece: build system com grafo tipado, `std.json`, cross-compilação, `zig cc`/`zig test`
para C, e um único binário sem dependências de runtime no CI.

## Decisão
Zig é usado **apenas no host** — build, ferramentas e testes. Nunca como parte do binário
de jogo em alvo console, nunca como codegen para m68k/Z80/6502. O `build.zig` é um
orquestrador fino: toda decisão vem do `ToolchainPlan` resolvido a partir do `.ads`.

## Consequências
### Positivas
- Build reproduzível com uma versão pinada, sem `pip install` / `npm`.
- Schema validation e resolução de target são código tipado e testável.
- `zig test` roda os testes do core C no host sem toolchain extra.

### Negativas
- Zig ainda muda entre versões; pins obrigatórios e upgrades dedicados.
- Contribuidores precisam de Zig, mesmo que só escrevam C. Aceito: é um download.
- Não podemos usar Zig para escrever partes do runtime por alvo (não cross-compila).

## Alternativas consideradas
| Alternativa | Motivo da rejeição |
|---|---|
| CMake + Python | toolchain files + scripts sem tipo; já é o status quo ruim |
| Make | sem validação, sem grafo |
| Rust/cargo | excelente, mas puxa mais superfície de linguagem para o projeto |
| Node/TypeScript | runtime extra, tipagem erodida em config |

## Critério de revisão
Se o Zig quebrar builds a cada release sem correção fácil (2 upgrades consecutivos
dolorosos), migrar o orquestrador para um binário Rust ou C++ próprio, mantendo o mesmo
`ToolchainPlan` — o plano é a interface, a linguagem é detalhe.
