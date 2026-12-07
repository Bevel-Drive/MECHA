# Roadmap

## Horizonte 3 semanas — fatia vertical
Ver `docs/plans/3-semanas.md`. Critério de sucesso: um jogo compila para host + 2 alvos
reais, sem editar o jogo.

## Fase 0 — Fundação (semanas 1–3)
- [x] Auditoria de viabilidade, arquitetura, glossário
- [x] Schemas `mecha.ads/1` e `mecha.gds/1` + alvos de exemplo
- [x] Convenções de código, nomes, layout, workflow de IA
- [x] ADRs 0001–0006
- [ ] Validador em Zig (substitui `tools/validate.py`)
- [ ] `ToolchainPlan` + `mecha build --explain`
- [ ] Gerador de `mecha_caps.h`
- [ ] RAL host (SDL3) + API `rasterizer_programmable`
- [ ] Lints: `lint-names`, `lint-layers`, `lint-symbols`

## Fase 1 — Primeiro alvo real (semanas 2–4)
- [ ] `.ads`/`.gds` do GBA completos e conformidade nível 2
- [ ] RAL GBA: modos 0/3/4, OAM, paleta, DMA, input, timer
- [ ] Pipeline de assets: PNG→tile planar/chunky, quantização por paleta
- [ ] Jogo de referência (1 tela)

## Fase 2 — Prova de portabilidade (semanas 3–6)
- [ ] Segundo alvo: Genesis (VDP, PSG, header Sega) **ou** host-Vulkan
- [ ] Conformidade rodando em emulador headless na CI
- [ ] `targets/STATUS.md` gerado
- [ ] `mecha targets --status`, `mecha validate`, `mecha conform run`

## Fase 3 — Expansão de alvos
Ordem por custo crescente: **NES** (cc65) → **PS1** (PSn00bSDK) → **Dreamcast** (KOS) →
**SNES** (bloqueado por toolchain) → **Master System** (SDCC).

Cada alvo novo deve exigir **zero** mudança em `src/core`. Se exigir, o modelo está errado —
abrir ADR antes de implementar.

## Fase 4 — Produtividade
- [ ] `mecha-tool`: atlas, fonte bitmap, áudio (PSG/ADPCM/BRR), verificação de orçamento
- [ ] Lua: bindings de gameplay + hot-reload no host
- [ ] Debug: overlay de estatísticas por alvo, símbolos no emulador
- [ ] `mecha doctor` — diagnostica toolchain, versão, permissões, emuladores

## Fora de escopo permanente
Editor visual · emulador · backend de CPU · SDK proprietário · 3D em `tile_sprite_scanline`.

## Como o roadmap muda
Por PR em `ROADMAP.md` + justificativa. Item novo só entra se sair outro, ou se o
mantenedor-chefe aprovar aumento de escopo explicitamente.
