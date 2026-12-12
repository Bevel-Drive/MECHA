# Roadmap Sênior — tarefas delegáveis a agentes

> Objetivo: transformar o MECHA em algo que **compila e roda**, uma tarefa auditável por vez.
> Cada tarefa aqui foi dimensionada para **≥1 semana de um Sênior** (com agente), com escopo
> fechado, spec existente e critério de aceitação executável.
>
> Regra de ouro: **uma tarefa = um PR**. Se o agente entregar 3 tarefas num PR, rejeitar por
> tamanho antes de olhar o código (`docs/conventions/ai-workflow.md`, trava 4).

---

## 1. Situação atual (o que já existe)

| Camada | Estado |
|---|---|
| `.ads`/`.gds` (ZON) + modelo tipado + validador | ✅ semana 1 |
| MSL `mecha.abi/1` + contrato `mecha_ral_t` | ✅ |
| Sonda de ABI + comparador | ✅ host; ⚠️ Genesis sem toolchain |
| `ToolchainPlan` + resolver determinístico | ✅ semana 1 |
| Emissor de JSON Schema (editores) | ✅ |
| Gerador de `mecha_caps.h` | ✅ **S1** |
| Runner de conformidade | ✅ **S2** |
| RAL host | ❌ **S3** |
| Pipeline de assets | ✅ **S4** |
| RAL GBA / Genesis | ❌ **S5**, **S7** |
| Emissor Ninja | ❌ **S6** |

## 2. Grafo de dependências

```
S1 caps ──┬──► S3 ral-host ──► S8 determinismo
          ├──► S5 ral-gba ──► S7 ral-genesis
          ├──► S6 ninja
          └──► S2 conform ──► (todas as RAL usam)
S4 assets ─────► S5, S7
```

S1, S2 e S4 feitas. A proxima e **S3** (RAL host), que destrava S5, S6 e S7.
S3 e S5 dependem de S1+S2. S7 depende de S5.

## 3. As nove tarefas

| ID | Tarefa | Semanas | Depende | Entrega verificável |
|---|---|---|---|---|
| **S1** | Gerador de `mecha_caps.h` | 1 | — | ✅ **feito** — `zig build caps`, goldens, compila em x86-64 e ARM Thumb |
| **S2** | Runner de conformidade + relatório | 1.5 | S1 | ✅ **feito** — `zig build conform`, checksum, goldens, recusa nível 2 |
| **S3** | RAL host (SDL3 + SDL_GPU) | 2 | S1, S2 | ⚠️ **parcial** — RAL de software (`host_soft`) com 120 frames determinísticos; janela SDL3 pendente de ambiente |
| **S4** | Pipeline de assets v1 | 2 | — | ✅ **feito** — PNG → `.mts`, quantização inteira, determinístico |
| **S5** | RAL GBA completa | 2.5 | S1, S2, S4 | modos 0/3/4, OAM, DMA, input, timer; nível 2 no mGBA |
| **S6** | Emissor Ninja | 1 | S1 | `build.ninja` com paridade de comandos ao backend `direct` |
| **S7** | RAL Genesis | 3 | S5, S2 | VDP + PSG/YM2612 + header checksum; nível 2 no BlastEm |
| **S8** | Determinismo e replay | 1 | S3 | mesmo input ⇒ mesmo hash de frame em N execuções |
| **S9** | Bindings Lua (host) | 2 | S3 | script roda gameplay, hot-reload no host, sem Lua em 8/16 bits |

## 4. Por que cada uma custa ≥1 semana

O que **não** é óbvio para quem só vê o título:

- **S1** parece um gerador de 100 linhas. Não é: precisa derivar macros de capability a partir
  do `.gds` (planos, sprites/linha, paleta, efeitos), emitir `MECHA_ABI_*` do `.ads`,
  respeitar `absent[]` como negação, ser determinístico, e o header gerado precisa compilar
  **nos dois mundos** (host C99 `-pedantic` e `thumb-freestanding-eabi`) com a sonda de ABI.
- **S2** parece "rodar um comando e comparar". Não é: o relatório precisa ser assinado
  (checksum), o runner precisa funcionar sem emulador (host) e com emulador (GBA/Genesis),
  e a comparação precisa **falhar** quando o `expected` é adulterado — senão é teste
  decorativo.
- **S3** é a primeira RAL: ciclo de vida, vblank, input normalizado, e um modo headless
  determinístico para CI. SDL3 em CI sem display é a parte que ninguém estima.
- **S4** inclui escrever um **inflate** (RFC 1951) em Zig. É o único jeito de ler PNG sem
  dependência externa, e a stack é fechada.
- **S5/S7** são hardware real: startup, linker, header com checksum, limites por scanline.

## 5. Contrato de aceitação comum (vale para todas)

Toda tarefa só é aceita se:

```sh
zig build check                       # validate + test + schema + no-python
zig build validate                    # 3 alvos, 0 diagnóstico
```

…continuarem verdes, **e**:

1. Nenhuma linguagem fora da stack (ADR 0008). `zig build no-python` é o mínimo.
2. Nenhuma dependência externa nova sem ADR.
3. `src/core` sem `#ifdef` de plataforma e sem `stdio`/`malloc`.
4. Todo artefato gerado em `build/`, nunca versionado.
5. Teste novo que **falha** quando a implementação é revertida.
6. A tarefa toca **somente** os arquivos da lista permitida no prompt.

## 6. Sinais de slop por tarefa (checklist do labeler)

Além do checklist genérico de `AGENTS.md` §7:

| ID | O agente vai tentar… | Isso é slop porque… |
|---|---|---|
| S1 | inventar `MECHA_HAS_*` que não existe no `.gds` | capability inventada é o pecado capital (ADR 0006) |
| S1 | gerar header que só compila no host | a prova é compilar nos dois mundos |
| S2 | "comparar" sem poder falhar | teste tautológico |
| S2 | parsear relatório com `std.json` e ignorar checksum | transporte corrompido passaria |
| S3 | usar `SDL_Delay` como contador de frame | timing não determinístico em CI |
| S3 | `printf`/`std.debug.print` no caminho de frame | core é freestanding; use `mecha_ral_debug_write` |
| S4 | baixar `stb_image.h` | dependência sem ADR; e é C++-ish, não auditável |
| S4 | quantizar com `float` | alvos sem FPU; MSL R12 |
| S5 | esconder limite de sprites/scanline | esconde a restrição real do VDP |
| S6 | emitir `build.ninja` sem escapes de espaço | quebra com caminho com espaço |
| S7 | assumir `int` de 32 bits | m68k com `-mshort` é outra ABI |

## 7. Ordem de execução recomendada

1. **S1** (desbloqueia tudo) — 1 semana.
2. **S2** em paralelo com **S4** — outra sessão de agente.
3. **S3** — primeira coisa que "roda".
4. **S5** — primeiro hardware real.
5. **S6** — quando o build passar de ~60 arquivos.
6. **S7**, **S8**, **S9**.

Se **S3** não fechar em 2 semanas, o problema não é o agente: é o contrato da RAL. Parar e
rever `docs/specs/portable-api.md` antes de começar S5.

## 8. Prompts prontos

| Arquivo | Tarefa |
|---|---|
| `prompts/codex/S1-caps-generator.md` | gerador de `mecha_caps.h` |
| `prompts/codex/S2-conformance-runner.md` | runner de conformidade |
| `prompts/codex/S3-ral-host.md` | RAL host SDL3 |
| `prompts/codex/S4-asset-pipeline.md` | PNG + tiles + quantização |

S5–S9 ainda não têm prompt: **não escreva o prompt antes de S3 existir**. Um prompt de RAL
GBA escrito hoje inventaria detalhes que só a primeira RAL vai revelar.
