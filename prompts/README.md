# Prompts

Prompts versionados, porque um prompt é código: ele muda o comportamento do repositório.

| Arquivo | Uso |
|---|---|
| `codex-system.md` | system prompt do agente principal (escrita) |
| `auditor-system.md` | system prompt do agente revisor (ataque) |
| `task-template.md` | template de tarefa para colar no agente |

## Regra de uso

1. O agente de **escrita** e o agente de **auditoria** nunca são a mesma sessão.
2. Todo prompt cita a spec e a lista de arquivos permitidos.
3. Se o agente desobedecer, a correção é no prompt ou no lint — nunca "conversar mais".

## Versionamento

Mudou um prompt → `CHANGELOG.md` com a entrada `prompt:`. Mudança de prompt que altera
comportamento de forma relevante exige rodar a suíte de tarefas de calibração
(`prompts/calibration/`) e comparar o diff de resultados.
