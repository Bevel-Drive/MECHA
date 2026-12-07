# 01 — Auditoria de Viabilidade

> Status: **Aprovado com escopo reduzido**
> Autor: auditoria técnica inicial
> Revisores exigidos para mudança de veredito: 1 mantenedor + 1 ADR

---

## 1. Veredito em uma página

**O conceito é viável. O escopo enunciado não é.**

A frase "framework que compila jogos para centenas de arquiteturas, com `.ads`/`.gds`
declarativos e codegen próprio" descreve, se implementada ao pé da letra, algo na ordem de
**80 a 150 pessoas-ano** — o tamanho de um projeto como o próprio MAME (que tem ~30 anos de
história e não gera jogos, apenas os executa).

A versão **viável e ainda assim ambiciosa** do MECHA troca uma palavra:

| Enunciado original | Reenunciado viável |
|---|---|
| "Engine multi-plataforma que compila para N arquiteturas" | "**Orquestrador de build + camada de portabilidade** que delega codegen a toolchains consagrados e formaliza o hardware em dados" |
| "Escrever compiladores/backends para cada CPU" | "**Nunca** escrever backend de CPU. Consumir GCC, LLVM, cc65, SDCC, WLA-DX, llvm-mos" |
| "Uma API gráfica que abstrai SDL, OpenGL, Vulkan, VDP, PPU, RSP" | "Uma API de **render por perfil de pipeline** (tile/sprite, raster fixo, raster programável)" |
| "Roda em qualquer arquitetura" | "Roda no **host** (SDL3 + Vulkan/GL) e em **N alvos retro** via RAL (Runtime Adaptation Layer)" |

O que o MECHA **é**: o que o `zig build` + `devkitPro` + `SGDK` + `CMake toolchain files`
deveriam ter sido se tivessem sido projetados juntos, com o hardware **declarado em dados**
e não hardcoded em `#ifdef`.

O que o MECHA **não é**: um compilador, um emulador, um substituto do MAME, nem uma engine
de render AAA.

---

## 2. A analogia com o MAME está errada — e isso importa

MAME tem um `.xml` por máquina (`mame -listxml`), com CPU, clock, memória, dip switches,
disposição de ROMs. É tentador copiar. Mas há uma assimetria fundamental:

```
MAME:   dados de hardware  →  emulador genérico  →  executa binário existente
MECHA:  dados de hardware  →  ???                →  PRODUZ binário novo
```

O `???` é a parte que o MAME não tem e que custa caro: **codegen + ABI + runtime + layout de
cartucho**. Um emulador só precisa *entender* o hardware. Um compilador precisa *usar* o
hardware corretamente, e um jogo precisa de libc, alocador, pilha, tabela de vetores, DMA,
pipeline de assets e formato de mídia.

O paralelo correto não é MAME. É a combinação de:

- **CMake toolchain files** (declarar toolchain sem hardcode) — a parte "certa" da ideia;
- **devkitPro / libdragon / SGDK / KOS** (runtime por alvo) — a parte que dá trabalho;
- **Zig `std.Target`** (target description como dado de primeira classe);
- **Godot export templates** (um backend por alvo, não um gerador universal).

**Conclusão da seção:** `.ads`/`.gds` são *excelentes* como camada de declaração e
validação. São *insuficientes* como mecanismo de geração de código. O valor não está no
arquivo: está no **runtime que o arquivo seleciona**.

---

## 3. Cobertura real das toolchains (o risco nº 1)

A pergunta "o LLVM tem acesso a todas as arquiteturas?" tem resposta objetiva: **não, e
nem perto**. Levantamento dos alvos que interessam a um framework de jogos:

| Alvo | CPU | Codegen disponível | LLVM? | Observação |
|---|---|---|---|---|
| PC (host) | x86-64 / ARM64 | Clang, Zig | ✅ | trivial |
| Xbox OG | Pentium III | nxdk (Clang) | ✅ | DirectX 8, não Vulkan |
| Xbox 360 | Xenon PPC | toolchains de pesquisa | ⚠️ | sem SDK aberto estável |
| GBA | ARM7TDMI | devkitARM | ✅ | Thumb é obrigatório no cartucho |
| NDS | ARM9 + ARM7 | devkitARM | ✅ | dual-core assimétrico |
| 3DS | ARM11 | devkitARM | ✅ | shaders PICA200 proprietários |
| Switch | Cortex-A57 | devkitA64 | ✅ | homebrew apenas (sem SDK oficial) |
| PS1 | MIPS R3000A | PSn00bSDK (GCC) | ✅ | GTE é coprocessador fixo |
| PS2 | EE R5900 + VU0/1 | ps2sdk (GCC) | ✅ | VU exige microcódigo |
| N64 | MIPS R4300i | libdragon (GCC) | ✅ | RSP/RDP, microcódigo |
| PSP | MIPS Allegrex | pspsdk | ✅ | |
| GameCube / Wii | PowerPC 750 | devkitPPC | ✅ | GX é fixed-function |
| Dreamcast | SH-4 | KOS (GCC) | ❌¹ | LLVM removeu o backend SH |
| Saturn | SH-2 ×2 | Jo Engine (sh-elf-gcc) | ❌ | GCC ainda tem `sh-elf` |
| Genesis / Neo Geo | 68000 (+Z80) | SGDK / m68k-elf-gcc | ⚠️² | backend M68k do LLVM é recente e incompleto |
| Master System / GG | Z80 | SDCC | ❌ | |
| NES / C64 | 6502 | cc65, **llvm-mos** (fork) | ⚠️³ | llvm-mos é fork, não upstream |
| SNES | 65816 | 816-tcc (PVSnesLib) | ❌ | toolchain frágil |
| Atari 2600 | 6507 | DASM / cc65 | ❌ | 128 bytes de RAM; só asm |
| MSX, CPC, Spectrum | Z80 | SDCC | ❌ | |
| Mega Duck, Lynx | SM83 / 65C02 | SDCC / cc65 | ❌ | |

¹ SH foi removido do LLVM. ² M68k existe mas sem validação de ABI para bare-metal 68000.
³ llvm-mos é um fork mantido à parte; não é "LLVM suporta 6502".

**Números:** dos ~20 alvos realistas, o LLVM cobre **~60%** e o GCC cobre **~75%**, com
sobreposição parcial. Para 8 bits (6502, Z80, 65816) **não existe** backend LLVM utilizável
em produção, e nenhum deles está no caminho crítico do LLVM.

**Consequência de projeto (inegociável):** MECHA não pode ter "um compilador". Precisa de
um **registro de toolchains** com backends plugáveis, onde o `.ads` declara *qual família*
de compilador usar, e o MECHA apenas invoca, com flags derivadas do `.ads`. Isso é o que o
ADRs 0001 e 0002 formalizam.

---

## 4. Os seis riscos duros

### R1 — Cobertura de codegen (seção 3)
Mitigação: delegação total. MECHA nunca emite código de máquina. **Custo evitado: décadas.**

### R2 — ABI, libc e imagem de memória por alvo
Cada alvo precisa de: vector table, header de cartucho (checksum da Nintendo, header da
Sega, boot do CD), linker script, startup, `memcpy/memset` otimizados, alocador (ou nenhum),
pilha, e política de `bss`. Isso é **por alvo**, não por arquitetura: dois alvos com o mesmo
CPU (Genesis e Neo Geo) têm headers e mapas de memória diferentes.

Mitigação: a RAL (`mecha-ral-<target>`) é o único lugar onde isso vive, e é validada por
uma **suíte de conformidade** executável (ver §7). **Custo: 1 a 4 semanas por alvo.**

### R3 — Abstração gráfica que atravesse 1977–2025
Não existe uma API única que sirva para o TIA (Atari 2600, "CPU é o GPU") e para Vulkan.
A saída é **não abstrair o pipeline, e sim o *modelo* de pipeline**:

| `pipeline_model` | Alvos | Abstração exposta |
|---|---|---|
| `tile_sprite_scanline` | NES, SNES, Genesis, SMS, GBA, Neo Geo | plano de tiles, sprites/OAM, paleta indexada, scroll por scanline, DMA de VRAM, limites (sprites/linha) |
| `framebuffer_chunky` | Atari 2600, C64, Lynx | framebuffer de baixa profundidade, ciclos de CPU como orçamento |
| `rasterizer_fixed` | PS1, N64, GameCube, PS2, Saturn | triângulos com estado fixo, blending por equação, sem shaders |
| `rasterizer_programmable` | host, Xbox, 3DS, Switch | shaders, uniform buffers, render passes |

Um jogo MECHA declara um **render profile** (`retro_tile`, `retro_raster`, `modern`) e o
build **falha explicitamente** se o alvo não satisfizer, em vez de degradar em silêncio.
Esse é o único jeito de manter sanidade. Ver `docs/specs/portable-api.md`.

### R4 — Pipeline de assets
PNG → tiles planar/chunky, com quantização por paleta alvo; WAV → PSG, ADPCM, BRR, XA;
fonte → bitmap com kerning. É trabalho de engenharia *grande* e chato, e é onde a maioria
dos frameworks morre. Mitigação: começar com **um** formato de entrada (PNG indexado) e
**um** de saída por modelo de tile, rejeitando todo o resto com erro claro.

### R5 — GPLv3 vs. toolchains proprietárias (**risco jurídico, não técnico**)
GPLv3 é incompatível com linkagem contra SDKs proprietários (Switch/PS5/Xbox oficiais).
Isso significa que MECHA **nunca** poderá oficialmente suportar um SDK fechado, a menos que
haja exceção de linkagem. Além disso, um jogo linkado ao runtime GPLv3 **herda GPLv3** —
o que mata adoção comercial.

Mitigação recomendada (ADR 0005), mantendo o espírito do projeto:
- `runtime/` e `core/` → **LGPL-3.0-or-later** (jogos podem linkar sem virar GPL);
- `tools/`, `src/build/`, `docs/` → **GPL-3.0-or-later**;
- ou GPLv3 + **MECHA Game Exception** explícita.

Decisão é do dono do projeto, mas precisa ser tomada **antes** do primeiro contribuidor
externo, não depois.

### R6 — Escopo e "behemoth"
O projeto tem ~11 subsistemas. Um único dev + uma IA em 3 semanas produz algo real apenas
se **um** caminho for escolhido e os outros forem explicitamente adiados por escrito.
Mitigação: `docs/plans/3-semanas.md` com *kill criteria* por semana.

---

## 5. Números honestos

Premissas: 1 dev experiente, 1 agente de IA (Codex) em modo "spec-first", ~30h/semana de
trabalho humano efetivo (auditoria consome mais tempo do que digitar).

| Entregável | LOC estimada | Tempo com IA + auditoria |
|---|---|---|
| Schemas `.ads`/`.gds` + validador | 1.5k | 4–6 dias |
| Build orchestrator (Zig) com 1 alvo host | 2k | 5–7 dias |
| RAL host (SDL3) + API de render `retro_tile` | 2k | 1 semana |
| RAL GBA completo (vídeo, input, áudio, linker, header) | 3–5k | 3–6 semanas |
| RAL Genesis (m68k + VDP + PSG/YM2612 + header) | 4–6k | 4–8 semanas |
| Suíte de conformidade executável (por alvo) | 1k | 1 semana (inicial) |
| Pipeline de assets (PNG→tiles, 2 modelos) | 1.5k | 1–2 semanas |

**Um alvo retro "de verdade" (não demo) custa 1–2 meses de trabalho sênior.** Isso não é
pessimismo: é o mesmo custo que devkitPro, libdragon e SGDK pagaram cada um por si.

Portanto, em 3 semanas, a meta correta é:

> **Uma fatia vertical que prove o *contrato*, não a cobertura.** Um jogo (Pong-like ou
> shoot'em up de uma tela) que compile para **host + 2 alvos reais**, com o `.ads`/`.gds`
> validado, a RAL trocável por build flag, e a conformidade rodando em emulador na CI.

Se isso funcionar, a arquitetura está provada e cada alvo novo é trabalho incremental
previsível. Se não funcionar, descobrimos em 3 semanas e não em 2 anos — que é exatamente o
ponto de fazer a fatia vertical primeiro.

---

## 6. Estratégia técnica recomendada

```
            ┌──────────────────────────────────────────────┐
            │  jogo (C99 + headers MECHA, opcional Lua)    │
            └───────────────────────┬──────────────────────┘
                                    │  API portátil (capability-gated)
            ┌───────────────────────▼──────────────────────┐
            │  mecha-core   (sem I/O, sem malloc, sem OS)  │
            └───────────────────────┬──────────────────────┘
                                    │  RAL interface (vtable estática, link-time)
   ┌────────────────┬───────────────┼───────────────┬────────────────┐
   ▼                ▼               ▼               ▼                ▼
ral-host        ral-gba        ral-genesis     ral-ps1          ral-<novo>
(SDL3/Vulkan)   (devkitARM)    (m68k-elf-gcc)  (PSn00bSDK)
   │                │               │               │
   └────────────────┴───────┬───────┴───────────────┘
                            ▼
            ┌──────────────────────────────────────┐
            │  mecha-build (Zig)                   │
            │  .ads + .gds  →  ToolchainPlan      │
            │  valida → invoca cc/as/ld → empacota │
            └──────────────────────────────────────┘
```

**Regras de ferro:**
1. `mecha-core` não conhece nenhum alvo, nenhum `#include` de plataforma, nenhum `malloc`.
2. Toda chamada de sistema passa por `mecha_ral_*`, resolvida em link-time (zero overhead,
   sem ponteiro de função em alvos de 8 bits).
3. Todo dado de hardware vem de `.ads`/`.gds` validado pelos tipos de `src/build/model.zig`; nada de `#ifdef
   PLATFORM_X` no código portátil.
4. Zig é **host-only**: build system, ferramentas, testes, fuzzing. Zig não compila para
   m68k/Z80/6502 e não vai compilar.
5. Lua é **opcional por capacidade** (`host.scripting.lua`) e só existe onde há ≥32 bits e
   ≥64 KiB de RAM. Nunca em 8/16 bits.

---

## 7. Critérios de morte (kill criteria)

O projeto deve ser **abortado ou reescopado** se, ao fim da semana 3:

- [ ] O mesmo código-fonte de jogo não compilar para host **e** ≥2 alvos reais;
- [ ] A troca de alvo exigir editar arquivos do jogo (quebra do contrato);
- [ ] A conformidade precisar de inspeção manual para passar (não automatizável);
- [ ] O `.ads` de um alvo não conseguir expressar uma restrição real (ex.: sprites por
      scanline no Genesis) sem código imperativo;
- [ ] O tempo por alvo novo não for mensurável e decrescente.

Se 3 ou mais falharem: **o modelo está errado**, não o esforço. Reescopar para
"export templates para 3 alvos" e seguir.

---

## 8. Prior art obrigatório (ler antes de codar)

| Projeto | Por que importa |
|---|---|
| **devkitPro** | organograma de toolchains + libs por alvo; o melhor exemplo de "N alvos, um padrão" |
| **libdragon** (N64) | C moderno em hardware de 1996; RSP/RDP abstraídos com sanidade |
| **SGDK** (Genesis) | m68k + VDP + header; código-fonte didático |
| **KallistiOS** (Dreamcast) | camada HAL/port por trás de API POSIX-like |
| **PSn00bSDK** | MIPS + GTE sem SDK oficial |
| **llvm-mos** | como se faz um backend 6502 *de verdade* (e por que é um fork) |
| **cc65** | 6502 multi-plataforma: um compilador, N runtimes |
| **Zig `std.Target`** | target description como dado + query API |
| **CMake toolchain files** | o que fazer e o que **não** fazer em declaração de build |
| **MAME `-listxml`** | schema de hardware em dados (referência de modelagem, não de escopo) |
| **SDL3** (não SDL2) | camada de host; `SDL_GPU` já abstrai Vulkan/D3D12/Metal |

---

## 9. O que muda no seu plano original

| Proposta | Decisão |
|---|---|
| C/C++ + Assembly por arquitetura | ✅ C99 como língua franca; asm apenas em `ral-*/startup` e hot paths |
| Zig para build e testes | ✅ **host-only**, e é uma ótima escolha |
| Lua para scripting | ⚠️ opcional, capability-gated, host e alvos ≥32 bits |
| LLVM como compilador universal | ❌ **descartado como premissa**; vira "mais uma família de toolchain" |
| SDL + OpenGL + Vulkan | ✅ só no RAL host; SDL3 com `SDL_GPU` |
| Shader languages por console | ⚠️ apenas em `rasterizer_programmable`; retro usa `gds` declarativo |
| GPLv3 | ⚠️ precisa de ADR 0005 antes do 1º contribuidor |

**Nota sobre "Shader Languages próprias da SEGA/Nintendo":** não são shaders no sentido
moderno. São *pipelines fixos com registradores* (VDP, RDP, GX) ou microcódigo (RSP, VU).
Modelá-los como "shader language" leva a uma abstração que não serve para nenhum dos dois
lados. Modelá-los como **capabilities declaradas em `.gds`** é o que escala.

---

## 10. Resumo executivo

- Viável? **Sim**, com escopo de "orquestrador + RAL", não de "engine universal".
- Em 3 semanas? **Uma fatia vertical com 2 alvos reais, sim.** Cobertura ampla, não.
- LLVM resolve tudo? **Não.** ~60%, e 0% em 8 bits.
- `.ads`/`.gds` valem a pena? **Sim**, como contrato validável e como documentação
  executável do hardware — é o diferencial real do projeto.
- Maior risco? **Não é técnico: é jurídico (GPL) e de escopo.**
- Próximo passo: `docs/plans/3-semanas.md`.
