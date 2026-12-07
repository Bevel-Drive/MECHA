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

### Pendente
- Validador em Zig, `ToolchainPlan`, gerador `mecha_caps.h`.
- RAL host, RAL gba, RAL genesis.
- `LICENSE-EXCEPTION` (aguarda decisão do ADR 0005).
