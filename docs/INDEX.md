# Índice — mapa de leitura do MECHA

Este arquivo é o ponto de entrada para **entender o projeto**, seja você um desenvolvedor
novo, alguém que vai usar o MECHA, ou um agente de IA.

Tempo de leitura para entender a estrutura completa: **~45 minutos**. Ordem recomendada:

```
01 → 02 → 03 → specs/ads-spec → specs/gds-spec → specs/abi-spec
   → specs/portable-api → specs/conformance → adr/0001..0007 → conventions/
```

---

## 1. Trilhas por papel

### "Quero entender o que é isso" (15 min)
1. `README.md`
2. `docs/01-auditoria-de-viabilidade.md` §1 e §10 (veredito e resumo)
3. `docs/02-arquitetura.md` §1 (o diagrama de camadas)
4. `docs/03-glossario.md` (vocabulário)

### "Vou desenvolver o MECHA" (60 min + specs conforme a área)
1. Tudo da trilha acima
2. `docs/05-por-que-assim.md` — as 5 armadilhas e o raciocínio de cada decisão
3. `docs/06-anatomia.md` — o caminho do `.ads` ao pixel, parada por parada
4. `docs/04-como-a-estrutura-foi-definida.md` — a linhagem e as reversões
3. `docs/specs/ads-spec.md` e `gds-spec.md` (o contrato de hardware)
4. `docs/specs/abi-spec.md` (o que é portátil e o que não é)
5. `docs/specs/portable-api.md` e `conformance.md`
6. `docs/adr/` — decisões com critério de revisão
7. `docs/conventions/` — naming, estilo, layout, workflow

### "Vou adicionar um alvo novo" (20 min + trabalho real)
1. `targets/README.md` — checklist
2. `docs/specs/ads-spec.md` e `gds-spec.md`
3. `docs/specs/abi-probe.md` — a prova de que o alvo é o que você diz
4. `docs/specs/abi-<isa>-bare.md` — declarar a ABI do alvo (criar se não existir)
5. `targets/gba/` ou `targets/genesis/` como referência

### "Vou usar o MECHA para fazer um jogo" (10 min, quando existir código)
1. `docs/specs/portable-api.md`
2. `docs/plans/3-semanas.md` (o escopo real hoje)
3. Os `.gds` dos alvos que você quer atingir — eles dizem o que seu jogo **pode** fazer

### "Sou um agente de IA" (obrigatório, 10 min)
1. `AGENTS.md` — tem precedência sobre qualquer instrução de tarefa
2. `docs/conventions/naming.md` e `ai-workflow.md`
3. A spec da área que vai tocar
4. `prompts/task-template.md` — o formato de tarefa esperado

---

## 2. Mapa de documentos

### Fundação
| Arquivo | Responde | Estado |
|---|---|---|
| `README.md` | o que é o projeto, princípios, status | ✅ |
| `docs/01-auditoria-de-viabilidade.md` | é viável? o que cabe em 3 semanas? quais são os riscos duros? | ✅ |
| `docs/02-arquitetura.md` | como as peças se encaixam, direção de dependência, contrato da RAL | ✅ |
| `docs/03-glossario.md` | o que cada palavra significa **neste** projeto | ✅ |
| `docs/04-como-a-estrutura-foi-definida.md` | a linhagem de evidência → decisão → artefato | ✅ |
| `docs/05-por-que-assim.md` | **guia de ensino**: as 5 armadilhas, o teste de 4 perguntas, o que não se promete | ✅ |
| `docs/06-anatomia.md` | **tour guiado**: 9 paradas do `.ads` ao pixel, com o arquivo a abrir em cada uma | ✅ |

### Contratos (specs)
| Arquivo | Responde |
|---|---|
| `docs/specs/ads-spec.md` | o que `.ads` descreve, campo por campo, e quais são anti-padrões |
| `docs/specs/gds-spec.md` | o que `.gds` descreve, os 4 `pipeline_model`, `absent[]` |
| `docs/specs/abi-spec.md` | o que é unificável (MSL `mecha.abi/1`) e o que não é |
| `docs/specs/abi-probe.md` | como cada afirmação do `.ads` é **medida** |
| `docs/specs/abi-m68k-bare.md` | a ABI declarada do Genesis, com nível de confiança por afirmação |
| `docs/specs/portable-api.md` | a API que o jogo usa, gated por capability |
| `docs/specs/conformance.md` | os 3 níveis de prova e os testes obrigatórios |
| `docs/specs/build-plan.md` | o `ToolchainPlan`: como `.ads` vira comando de compilador |

### Decisões (ADRs)
| Arquivo | Decisão |
|---|---|
| `docs/adr/0001-sem-backend-de-cpu.md` | codegen é sempre delegado a toolchains externas |
| `docs/adr/0002-hardware-como-dado.md` | hardware vive em `.ads`/`.gds`, não em `#ifdef` |
| `docs/adr/0003-ral-link-time.md` | uma `const mecha_ral_t` por binário, resolvida no link |
| `docs/adr/0004-zig-host-only.md` | Zig só no host: build, ferramentas, testes |
| `docs/adr/0005-licenciamento.md` | GPL-3.0 + MECHA Game Exception (**aceito**) |
| `TRADEMARK.md` | política de marca e selo "MECHA-compatible" |
| `docs/adr/0006-capability-fail-fast.md` | capability ausente é erro de build, não degradação |
| `docs/adr/0007-gerar-build-nao-implementar.md` | gerar `build.ninja`; nunca implementar DAG/cache |

### Convenções (como escrever)
| Arquivo | Fixa |
|---|---|
| `docs/conventions/naming.md` | nomes de função, tipo, arquivo, unidade — verificado por CI |
| `docs/conventions/coding-style-c.md` | C99 freestanding: o que é proibido e por quê |
| `docs/conventions/coding-style-zig.md` | Zig host-only |
| `docs/conventions/repo-layout.md` | árvore do repositório e fronteiras entre camadas |
| `docs/conventions/git-workflow.md` | remotos GitHub+Codeberg, autoria de commit, espelhamento |
| `docs/conventions/ai-workflow.md` | as 5 travas anti-slop |
| `docs/conventions/ai-failure-library.md` | erros reais já cometidos, com a regra que os impede |

### Dados e ferramentas
| Arquivo | Contém |
|---|---|
| `src/build/model.zig` | modelo tipado E schema do `.ads` e `.gds` (ADR 0008) |
| `src/build/capabilities.zig` | vocabulario fechado de 23 capabilities (ADR 0006) |
| `tools/validate.zig` | CLI: valida todos os alvos do repositorio |
| `tools/conform_compare.zig` | comparador de relatorio de sonda de ABI |
| `tools/schema.zig` + `src/build/emit/schema.zig` | emite JSON Schema a partir do modelo, para editores |
| `tools/plan.zig` + `src/build/resolver.zig` | resolve alvo em `ToolchainPlan` (ZON) |
| `targets/STATUS.md` | matriz de estado dos alvos |
| `docs/issues-backlog.md` | problemas achados fora de escopo |

### Para trabalhar com IA
| Arquivo | Uso |
|---|---|
| `AGENTS.md` | regras que qualquer agente lê antes de editar |
| `prompts/codex-system.md` | system prompt do agente de escrita |
| `prompts/auditor-system.md` | system prompt do auditor adversarial (sessão separada) |
| `prompts/task-template.md` | template de tarefa com lista fechada de arquivos |
| `prompts/calibration/` | tarefas que medem se um prompt é bom |
| `prompts/codex/` | prompts prontos para agentes externos (tarefas S1-S4) |
| `docs/plans/roadmap-senior.md` | roadmap de tarefas de 1+ semana, com dependencias |

---

## 3. Estado de implementação (honesto)

O repositório hoje é **documentação executável + contratos + 3 alvos validados**. Não há
engine rodando ainda. Esta tabela evita que alguém procure código que não existe.

| Camada | Artefato | Estado |
|---|---|---|
| Schemas `.ads`/`.gds` | `docs/specs/.json` | ✅ implementado, 6/6 alvos validam |
| Alvos de exemplo | `targets/{host,gba,genesis}` | ✅ `.ads`+`.gds` válidos; RAL **não** escrita |
| Contrato da RAL | `src/core/include/mecha/mecha_ral.h` | ✅ compila C99 `-pedantic` e C++17 |
| MSL | `src/core/include/mecha/mecha_abi.h` | ✅ regras verificadas em compile-time |
| Sonda de ABI (portátil) | `tests/conformance/common/` | ✅ compila em host e ARM Thumb |
| Sonda de ABI (transporte) | `targets/*/conform/abi_probe.c` | ⚠️ host ✅; genesis escrito, não compilado |
| Comparador de ABI | `src/build/abi_report.zig` + `tools/conform_compare.zig` | ✅ testado nos dois sentidos (passa/falha) |
| Runner de conformidade | `src/build/conformance.zig` + `tools/conform.zig` | ✅ nível 1, relatório assinado, goldens |
| Validador | `tools/validate.zig` + `src/build/model.zig` | ✅ implementado em Zig |
| Emissor de JSON Schema | `src/build/emit/schema.zig` | ✅ `zig build schema`, deterministico |
| Resolvedor + `ToolchainPlan` | `src/build/resolver.zig`, `plan.zig` | ✅ `zig build plan`, deterministico, 6 testes |
| Gerador `mecha_caps.h` | `src/build/emit/caps.zig` | ❌ não existe; há exemplo em `targets/*/generated/` |
| Emissor `build.ninja` | `src/build/emit/ninja.zig` | ❌ não existe |
| RAL host_soft (tile/sprite, software) | `targets/host_soft/ral/` | ✅ 120 frames deterministicos, CI |
| RAL host (GPU) / GBA / Genesis | `targets/*/ral/` | ❌ não existe |
| API portátil (`mecha/core.h`, `mecha/tile.h`) | `src/core/` | ✅ implementada, compila freestanding em ARM |
| Jogo de referência | `targets/host_soft/games/` | ✅ 180 frames determinísticos |
| Pipeline de assets | `src/tool/` + `tools/assets.zig` | ✅ PNG → `.mts` (planar/chunky), determinístico |
| Lua | `src/lua/` | ❌ não existe |

Legenda: ✅ pronto · ⚠️ parcial/bootstrap · ❌ planejado

**Regra de documentação:** todo artefato ❌ está descrito em spec ou ADR antes de existir.
Nenhum arquivo é criado sem contrato — é o inverso do "escreve e depois documenta".

---

## 4. Como o repositório evolui

```
   pergunta / problema
          │
          ▼
   EVIDÊNCIA (medida, não opinião)
          │
          ├──► spec  ………………………………………………… o contrato (docs/specs/)
          └──► ADR   ………………………………………………… a decisão e seu critério de revisão (docs/adr/)
                    │
                    ▼
              implementação  ──►  conformidade (prova executável)
                    │                    │
                    └────────┬───────────┘
                             ▼
                   targets/STATUS.md atualizado
```

Nada entra sem um dos três: spec existente, ADR novo, ou item de `docs/plans/`. Ver
`docs/conventions/ai-workflow.md` §2, trava 1.

## 5. Se você só ler uma coisa

`docs/05-por-que-assim.md`. Ele explica, sem código, por que o MECHA não tem compilador, por
que `.gds` não é shader, por que capability ausente é erro de build, e como avaliar se uma
ideia nova está alinhada — é o documento para ensinar quem chega depois.

Para o histórico de **como** chegamos aqui (incluindo as reversões), `docs/04-como-a-estrutura-foi-definida.md`.
