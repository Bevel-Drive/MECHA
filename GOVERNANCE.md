# Governança

## 1. Papéis

| Papel | Poderes | Como se torna |
|---|---|---|
| **Mantenedor-chefe** | voto de desempate, aprova ADR, define roadmap | fundador; sucessão por ADR |
| **Mantenedor de alvo** | aprova PRs de `targets/<alvo>/` | 3 PRs aceitos + domínio demonstrado |
| **Mantenedor de core** | aprova PRs de `src/core/` | indicado pelo chefe, histórico de auditoria |
| **Contribuidor** | PRs | primeira contribuição aceita |
| **Auditor** | pode bloquear qualquer PR com justificativa técnica | qualquer mantenedor |

## 2. Decisões

| Tipo de decisão | Quem decide | Registro |
|---|---|---|
| Adicionar alvo | mantenedor de alvo | PR com `.ads`/`.gds` + conformidade |
| Mudar schema | mantenedor-chefe + 1 core | ADR + bump de versão + migração |
| Nova dependência | mantenedor-chefe | ADR |
| Mudar licença | mantenedor-chefe + consentimento de todos os autores | ADR + issue pública de 30 dias |
| Mover alvo de `playable` → `certified` | 2 mantenedores | relatório de conformidade no PR |
| Depreciar alvo | mantenedor-chefe | ADR + 1 release de aviso |

## 3. Nenhuma decisão sem registro

Decisão que não está em ADR, spec ou roadmap **não existe**. Discussão em chat não vincula
ninguém. Isso é o que permite que agentes de IA e humanos participem sem degradar o projeto.

## 4. Regra de reversão

Toda decisão técnica tem `Critério de revisão` no ADR. Quando o critério é atingido, um ADR
novo substitui o antigo (o antigo fica como histórico, marcado `substituído por NNNN`).

## 5. Conflito de interesse

Quem contribui com um SDK/toolchain comercial não vota em ADR que afete esse alvo.
Mantenedores não podem aprovar PRs que só eles usam.

## 6. Fork e ecossistema

GPL-3.0 permite forks. Um fork pode ter seu próprio conjunto de alvos sem pedir permissão.
Pedimos (não exigimos) que forks:

- mantenham os schemas compatíveis (`mecha.ads/1`, `mecha.gds/1`);
- publiquem seus `.ads`/`.gds` de volta, se forem de hardware público;
- não usem a marca "MECHA" para distribuições incompatíveis com a conformidade.

## 7. Código de conduta

`CODE_OF_CONDUCT.md`. Violações: reporte ao mantenedor-chefe. Decisão em 7 dias.
