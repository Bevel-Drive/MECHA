# MECHA — Modular Engine Containing Hundreds of Architectures

> Não é uma game engine. É o **framework** que faz uma game engine compilar para hardware
> de 1977 a 2025 sem `#ifdef`.

```
 hardware  →  .ads / .gds (dados validados)  →  ToolchainPlan  →  RAL  →  binário
```

MECHA descreve cada alvo em **dados** (`.ads` para arquitetura, `.gds` para vídeo), delega
codegen a toolchains consagradas, e exige que toda promessa de hardware seja provada por uma
**suíte de conformidade executável**.

## O que já existe neste repositório

**Comece por [`docs/INDEX.md`](docs/INDEX.md)** — mapa de leitura por papel e estado
honesto de implementação.

| | |
|---|---|
| **Índice / mapa de leitura** | [`docs/INDEX.md`](docs/INDEX.md) |
| **Por que o MECHA é assim (ensino)** | [`docs/05-por-que-assim.md`](docs/05-por-que-assim.md) |
| **Anatomia: do `.ads` ao pixel** | [`docs/06-anatomia.md`](docs/06-anatomia.md) |
| Como a estrutura foi definida (histórico) | [`docs/04-como-a-estrutura-foi-definida.md`](docs/04-como-a-estrutura-foi-definida.md) |
| Auditoria de viabilidade | [`docs/01-auditoria-de-viabilidade.md`](docs/01-auditoria-de-viabilidade.md) |
| Arquitetura em camadas | [`docs/02-arquitetura.md`](docs/02-arquitetura.md) |
| Glossário normativo | [`docs/03-glossario.md`](docs/03-glossario.md) |
| Spec do `.ads` | [`docs/specs/ads-spec.md`](docs/specs/ads-spec.md) |
| Spec do `.gds` | [`docs/specs/gds-spec.md`](docs/specs/gds-spec.md) |
| Spec da API portátil | [`docs/specs/portable-api.md`](docs/specs/portable-api.md) |
| Spec da conformidade | [`docs/specs/conformance.md`](docs/specs/conformance.md) |
| Spec da ABI (`mecha.abi/1`) | [`docs/specs/abi-spec.md`](docs/specs/abi-spec.md) |
| Sonda de ABI (prova executável) | [`docs/specs/abi-probe.md`](docs/specs/abi-probe.md) |
| ABI declarada do Genesis | [`docs/specs/abi-m68k-bare.md`](docs/specs/abi-m68k-bare.md) |
| Spec do `ToolchainPlan` | [`docs/specs/build-plan.md`](docs/specs/build-plan.md) |
| Modelo, schema e vocabulario (Zig) | [`src/build/`](src/build) — ADR 0008 |
| Alvos de exemplo | [`targets/`](targets) — host, GBA, Genesis |
| Decisões (ADRs) | [`docs/adr/`](docs/adr) |
| Regras de código | [`docs/conventions/`](docs/conventions) |
| Plano de 3 semanas | [`docs/plans/3-semanas.md`](docs/plans/3-semanas.md) |
| Roadmap de tarefas senior | [`docs/plans/roadmap-senior.md`](docs/plans/roadmap-senior.md) |
| Prompts prontos para agentes | [`prompts/codex/`](prompts/codex) |
| Regras para IA | [`AGENTS.md`](AGENTS.md) |

## Começando

Requisitos: **Zig 0.17.1** e um `cc`. Sem Python, sem `pip` (ADR 0008).

```sh
zig build validate   # valida todos os .ads/.gds + o vocabulario de capabilities
zig build caps       # gera build/<family>/generated/mecha_caps.h
zig build conform    # roda a conformidade e compara com cases.zon
zig build assets -Dassets-dir=tests/assets   # PNG -> .mts no formato do alvo
zig build schema     # gera JSON Schema para editores em build/schema/
zig build check      # validate + caps + test + schema + guarda de stack
```

```
3 alvo(s) lido(s), 0 arquivo(s) com erro de parse, 0 diagnostico(s)
```

Os `.ads`/`.gds` sao **ZON**. O schema sao os tipos de `src/build/model.zig` (ADR 0008);
o JSON Schema em `build/schema/` e artefato gerado, so para editores.

### Conformidade de ABI

```sh
# 1. contrato da ABI de fonte (MSL), no host
cc -std=c99 -pedantic -Wall -Wextra -Werror -Wconversion \
   -Isrc/core/include -Ibuild/host/generated \
   tests/unit/mecha_abi_contract.c -o /tmp/abi && /tmp/abi

# 2. sonda de ABI: mede o alvo e escreve o relatorio
mkdir -p build/host/conform
cc -std=c99 -Isrc/core/include -Ibuild/host/generated -Itests/conformance/common \
   tests/conformance/common/*.c tests/conformance/host/abi_probe_host.c \
   -o build/host/conform/abi_probe_host
./build/host/conform/abi_probe_host build/host/conform/abi_report.bin

# 3. compara com o contrato declarado (falha se divergir)
./zig-out/bin/mecha-conform-compare build/host/conform/abi_report.bin \
                                    targets/host/conform/expected.zon
```

## Princípios

1. **Hardware é dado, não código.** `.ads`/`.gds` validados pelos tipos Zig; o core nunca vê
   `#ifdef`.
2. **Nunca escrever compilador.** Codegen é delegado (ADR 0001).
3. **Falhar no build, não no jogo.** Capability ausente é erro de build com caminho do campo
   no schema (ADR 0006).
4. **Provar, não prometer.** Cada capability declarada tem um teste que roda no alvo
   (`docs/specs/conformance.md`).
5. **C99 freestanding no core.** Sem I/O, sem heap obrigatório, sem plataforma.

## Status dos alvos

| Alvo | Arquitetura | `pipeline_model` | Estado |
|---|---|---|---|
| `mecha.host` | x86-64 / ARM64 | `rasterizer_programmable` | `validated` |
| `nintendo.gba` | ARM7TDMI | `tile_sprite_scanline` | `validated` |
| `sega.genesis` | 68000 + Z80 | `tile_sprite_scanline` | `validated` |

`validated` = schema e restrições OK, RAL ainda não implementada. A matriz real é gerada
por `mecha targets --status`; a tabela acima é editada à mão apenas enquanto o comando não
existe.

## Não-objetivos

Editor visual · emulador · backend de CPU · SDK proprietário · 3D em hardware de tiles.

## Licença

**GPL-3.0-or-later + MECHA Game Exception 1.0.**

Em duas linhas, que é o que todo mundo quer saber:

- **O framework é copyleft.** Se você modificar o MECHA, sua modificação precisa ser pública.
- **Jogos feitos com MECHA podem ser comerciais.** A exceção (`LICENSE-EXCEPTION`) permite
  distribuir o jogo sob os termos que você quiser, inclusive proprietários e com preço.

```
SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0
```

O nome e o logotipo **não** são licenciados junto com o código: ver
[`TRADEMARK.md`](TRADEMARK.md) (inclui a regra do selo "MECHA-compatible", que exige
conformidade nível 2 verificável).

Racional completo, incluindo por que não LGPL e por que não MPL:
[`docs/adr/0005-licenciamento.md`](docs/adr/0005-licenciamento.md).

Pendente: revisão da redação por advogado de PI e registro no INPI sob o CNPJ da Bevel Drive.
