# Changelog

Formato: [Keep a Changelog](https://keepachangelog.com/pt-BR/1.1.0/).
Versionamento: [SemVer](https://semver.org/lang/pt-BR/), com a ressalva de que
**schemas têm versão própria** (`mecha.ads/1`, `mecha.gds/1`).

## [Não lançado]

### Adicionado
- `docs/01-auditoria-de-viabilidade.md` — auditoria técnica com veredito, riscos e kill
  criteria.
- `docs/02-arquitetura.md` — camadas L0–L6, contrato da RAL, resolução de capabilities.
- `docs/03-glossario.md` — vocabulário normativo.
- `schemas/mecha-ads-1.schema.json` e `schemas/mecha-gds-1.schema.json`.
- Alvos de exemplo: `host` (rasterizer_programmable), `gba` (tile_sprite_scanline),
  `genesis` (tile_sprite_scanline, 68000+Z80).
- `docs/specs/` — ads, gds, API portátil, conformidade.
- `docs/conventions/` — naming, estilo C, estilo Zig, layout, workflow de IA.
- `docs/adr/` 0001–0006.
- `docs/plans/3-semanas.md`.
- `AGENTS.md`, `prompts/` (escrita, auditoria, template de tarefa).
- `tools/validate.py` — validador bootstrap (será substituído por `src/build/schema.zig`).
- `docs/specs/abi-spec.md` — MSL `mecha.abi/1`: 14 regras de ABI de fonte, sonda de ABI,
  separação entre ABI binária (verificada) e ABI de fonte (normatizada).
- `docs/specs/build-plan.md` — contrato do `ToolchainPlan` e derivação a partir do `.ads`.
- `docs/adr/0007-gerar-build-nao-implementar.md` — gerar build, não implementar build system.
- `src/core/include/mecha/mecha_abi.h` — regras MSL verificáveis em compile-time.
- `targets/{host,gba}/generated/mecha_caps.h` — exemplo da saída do gerador.
- `tests/unit/mecha_abi_contract.c` — contrato MSL; compila em host e em
  `thumb-freestanding-eabi` sem `#ifdef`.

### Alterado
- `toolchain.source_abi` passa a ser obrigatório no schema `mecha.ads/1` (campo novo;
  os três alvos do repositório foram atualizados). `toolchain.abi` agora documenta
  explicitamente que é a ABI **binária**.

### Pendente
- Validador em Zig, `ToolchainPlan`, gerador `mecha_caps.h`.
- RAL host, RAL gba, RAL genesis.
- `LICENSE-EXCEPTION` (aguarda decisão do ADR 0005).
