# Plano de 3 semanas — fatia vertical

> Objetivo: provar o **contrato**, não a cobertura.
> Kill criteria em `docs/01-auditoria-de-viabilidade.md` §7.

## Semana 1 — Contrato e host

| # | Entrega | Arquivo(s) | Pronto quando |
|---|---|---|---|
| 1.1 | Modelo e schema `mecha.ads/1`, `mecha.gds/1` | `src/build/model.zig` | **feito** — 3 alvos validam |
| 1.2 | Validador + mensagens com caminho do campo | `tools/validate.zig` | **feito** — `memory.regions: "a" e "b" se sobrepoem"` |
| 1.3 | `mecha.ads`/`mecha.gds` dos 3 alvos (ZON) | `targets/` | **feito** — `zig build validate` |
| 1.4 | `ToolchainPlan` + `--explain` | `src/build/plan.zig`, `src/build/resolver.zig`, `tools/plan.zig` | **feito** — determinístico, 6 testes, ZON no stdout |
| 1.5 | Gerador `mecha_caps.h` | `src/build/emit/caps.zig`, `abi_facts.zig`, `tools/caps.zig` | **feito** — derivado do .ads/.gds, goldens, determinístico |
| 1.6 | `mecha_ral.h` + `mecha_abi.h` (MSL) | `src/core/include/mecha/` | **feito** — C99 `-pedantic` e C++17 |
| 1.7 | RAL host mínima | `targets/host_soft/ral/` | **parcial** — RAL de software completa e determinística; janela SDL3 bloqueada (sem SDL3) |
| 1.8 | Conformidade nível 1 | `src/build/conformance.zig`, `tools/conform.zig` | **feito** — `zig build conform`, relatório assinado, 3 goldens |
| 1.9 | Sonda de ABI no host + comparador | `tests/conformance/common/`, `tools/conform_compare.zig` | **feito** — 17/17 campos, falha quando adulterado |
| 1.10 | Emissor de JSON Schema para editores | `src/build/emit/schema.zig`, `tools/schema.zig` | **feito** — `zig build schema`, deterministico, 4 testes |

**Saída da semana:** um `.ads`/`.gds` que *descreve* o PC e um executável que o respeita.

## Semana 2 — Primeiro alvo real (GBA)

Escolha do GBA por: toolchain estável (devkitARM), arquitetura simples, emulador
determinístico (mGBA), documentação pública excelente (GBATEK). **Não** escolha Genesis
primeiro: o 68000 + Z80 + VDP + header Sega multiplica as variáveis na primeira tentativa.

| # | Entrega | Pronto quando |
|---|---|---|
| 2.1 | `targets/gba/mecha.ads` + `mecha.gds` | `validated` |
| 2.2 | Linker script + startup + header do cartucho | emulador boota |
| 2.3 | RAL GBA: modo 3 (framebuffer) | cor sólida na tela = nível 1 |
| 2.4 | RAL GBA: modo 0 (tiles) + OAM + paleta | sprite se move |
| 2.5 | Pipeline de assets: PNG→tiles planar/chunky 4bpp | **feito** — `zig build assets`, formato em `docs/specs/asset-format.md` |
| 2.6 | Input + timer | gameplay responde |
| 2.7 | Conformidade nível 2 | `gds_sprite_max_per_scanline_is_exact` passa |

**Saída da semana:** se o item 2.7 falhar, o modelo está errado — pare e reescope.

## Semana 3 — Prova de portabilidade + governança

| # | Entrega | Pronto quando |
|---|---|---|
| 3.1 | Jogo de referência (1 tela, 300–600 LOC) | roda no host **e** no GBA, mesmo fonte |
| 3.2 | Segundo alvo: Genesis (VDP + PSG + header) **ou** host-Vulkan (SDL_GPU), o que custar menos | nível 1 + 2 |
| 3.3 | `zig build --target X` sem editar o jogo | zero `#ifdef` no jogo |
| 3.4 | CI: matriz host + gba (+ genesis) com emulador headless | PR bloqueia em falha |
| 3.5 | Lints: names, symbols, layers | verdes no repo |
| 3.6 | `targets/STATUS.md` gerado | 3 alvos listados com estado honesto |
| 3.7 | `prompts/` afinados com os erros reais da semana 1–2 | 5 entradas em `ai-failure-library.md` |

**Saída da semana:** a pergunta "dá para adicionar um alvo novo sem tocar no core?" tem
resposta medida em horas, não em opinião.

## Ordem de alvos recomendada (pós-semanas 3, por custo crescente)

1. **host** — referência semântica de tudo.
2. **GBA** — valida `tile_sprite_scanline` com toolchain moderna.
3. **Genesis** — valida 68000 + big-endian + DMA + orçamento de scanline.
4. **NES** (cc65) — valida `framebuffer_chunky`-adjacent e o caminho de 8 bits, sem heap.
5. **PS1** (PSn00bSDK) — valida `rasterizer_fixed` e o primeiro pipeline 3D.
6. **Dreamcast** (KOS) — valida SH-4 e streaming de mídia.
7. **SNES** — só quando houver `816-tcc` estável; até lá, `draft`.

## Anti-metas explícitas (não fazer nestas 3 semanas)

- Editor visual, inspector, hot-reload de cena.
- C++ no runtime, ECS sofisticada, sistema de reflexão.
- Suporte a 3D no GBA/Genesis.
- Lua no GBA.
- Áudio ADPCM (só PSG/registrador simples, se sobrar tempo).
- Qualquer backend de CPU próprio.
