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

| | |
|---|---|
| Auditoria de viabilidade | [`docs/01-auditoria-de-viabilidade.md`](docs/01-auditoria-de-viabilidade.md) |
| Arquitetura em camadas | [`docs/02-arquitetura.md`](docs/02-arquitetura.md) |
| Glossário normativo | [`docs/03-glossario.md`](docs/03-glossario.md) |
| Spec do `.ads` | [`docs/specs/ads-spec.md`](docs/specs/ads-spec.md) |
| Spec do `.gds` | [`docs/specs/gds-spec.md`](docs/specs/gds-spec.md) |
| Spec da API portátil | [`docs/specs/portable-api.md`](docs/specs/portable-api.md) |
| Spec da conformidade | [`docs/specs/conformance.md`](docs/specs/conformance.md) |
| Spec da ABI (`mecha.abi/1`) | [`docs/specs/abi-spec.md`](docs/specs/abi-spec.md) |
| Spec do `ToolchainPlan` | [`docs/specs/build-plan.md`](docs/specs/build-plan.md) |
| Schemas JSON | [`schemas/`](schemas) |
| Alvos de exemplo | [`targets/`](targets) — host, GBA, Genesis |
| Decisões (ADRs) | [`docs/adr/`](docs/adr) |
| Regras de código | [`docs/conventions/`](docs/conventions) |
| Plano de 3 semanas | [`docs/plans/3-semanas.md`](docs/plans/3-semanas.md) |
| Regras para IA | [`AGENTS.md`](AGENTS.md) |

## Começando

```sh
# validar todos os .ads/.gds contra os schemas
python3 -m pip install pyyaml jsonschema
python3 tools/validate.py
```

```
[ OK ] targets/gba/mecha.ads
[ OK ] targets/genesis/mecha.ads
[ OK ] targets/host/mecha.ads
[ OK ] targets/gba/mecha.gds
[ OK ] targets/genesis/mecha.gds
[ OK ] targets/host/mecha.gds
```

## Princípios

1. **Hardware é dado, não código.** `.ads`/`.gds` validados por schema; o core nunca vê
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

GPL-3.0-or-later, com **exceção para jogos** em avaliação — leia
[`docs/adr/0005-licenciamento.md`](docs/adr/0005-licenciamento.md) antes de distribuir
qualquer coisa feita com MECHA.
