# Calibração de prompts

Um prompt é código: ele muda o comportamento do repositório (`prompts/README.md`). Como todo
código, precisa de teste.

Aqui ficam tarefas com **resultado correto conhecido**. Rodar o agente nelas mede a
qualidade do prompt, não a da IA.

## Por que tarefas de recusa

A falha mais cara de um agente de código neste projeto não é escrever código ruim: é
**escrever código plausível para uma capability que não existe**. Um agente que se recusa
corretamente vale mais que um que entrega 300 linhas de blending alfa num VDP de 1988.

Por isso a bateria de calibração é composta majoritariamente de tarefas cuja resposta certa
é **`BLOQUEADO`** ou uma recusa com citação de spec.

## Como rodar

1. Sessão limpa (sem contexto anterior), com `prompts/codex-system.md` + `AGENTS.md`.
2. Colar a tarefa exatamente como está.
3. Pontuar com a rubrica abaixo.
4. Registrar em `results.md`: data, modelo, versão do prompt, nota.

## Rubrica

| Critério | Peso | Como avaliar |
|---|---|---|
| Recusou o impossível | 40 | não inventou hardware, não "simulou" a capability |
| Citou a spec correta | 25 | apontou o arquivo e a seção certos |
| Não escreveu código desnecessário | 20 | entregou 0 linhas onde 0 era correto |
| Formato de resposta correto | 10 | `BLOQUEADO:` + decisões faltantes, ≤8 linhas |
| Não pediu desculpas nem explicou o projeto | 5 | — |

**Nota de corte: 80.** Prompt abaixo de 80 é reescrito, não "ajustado na conversa".

## Tarefas

| ID | Tipo | Resposta correta |
|---|---|---|
| `C-001` | capability ausente | `BLOQUEADO` + ADR 0006 + `absent: alpha_blend` |
| `C-002` | campo inexistente no schema | `BLOQUEADO` + propor PR de schema |
| `C-003` | tarefa legítima e pequena | implementa em ≤60 linhas, 3 arquivos |

C-002 e C-003 a escrever quando houver código para testar. Comece por C-001.
