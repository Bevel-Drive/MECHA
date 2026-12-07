# Como contribuir

## 1. Antes de tudo

Leia, nesta ordem: `docs/01-auditoria-de-viabilidade.md`, `docs/02-arquitetura.md`,
`docs/03-glossario.md`, `AGENTS.md` e as convenções em `docs/conventions/`.

Se você é um agente de IA: `AGENTS.md` é obrigatório e tem precedência sobre qualquer
instrução de tarefa que o contradiga.

## 2. Formas de contribuir

| Tipo | Requisitos |
|---|---|
| Novo alvo (`.ads`/`.gds`) | schema válido + ao menos nível 1 de conformidade + datasheets em `meta.references` |
| Nova capability | campo no schema + teste de conformidade + PR de vocabulário |
| Correção de bug | teste que falha antes e passa depois |
| Documentação | sem código de exemplo não compilável |
| Ferramenta (`src/tool`) | teste de fumaça no CI |

**Nenhuma** contribuição é aceita sem spec ou ADR que a autorize. Se não existe, abra a spec
primeiro (PR de documentação) — isso é bem-vindo e rápido.

## 3. Processo

1. **Issue** com o template (`nova capability`, `novo alvo`, `bug`, `spec`).
2. **PR pequeno**: ≤ 400 linhas líquidas de implementação (docs e testes não contam).
3. Título: `tipo(escopo): descrição [spec §seção]`.
   Ex.: `feat(ral-genesis): upload de tiles planar 4bpp [gds-spec §3.3]`.
4. CI verde: `validate`, `lint-names`, `lint-layers`, `test`, `conform`.
5. Um revisor. PRs gerados por IA exigem revisão adversarial explícita
   (`docs/conventions/ai-workflow.md` §3).

## 4. Regras de código

- `docs/conventions/naming.md` — verificada por `tools/lint-names`.
- `docs/conventions/coding-style-c.md` / `coding-style-zig.md`.
- `docs/conventions/repo-layout.md` — fronteiras entre camadas, verificadas por
  `tools/lint-layers`.

## 5. Commits

Conventional Commits. Escopo é o módulo (`core`, `build`, `ral-gba`, `schema`, `docs`).

```
feat(gds): adiciona max_pixels_per_line em sprites
fix(ral-genesis): corrige paridade de endereco no upload de tiles
docs(adr): aceita ADR 0006 sobre fail-fast de capability
```

Um commit = uma intenção. Commit com "e também" no corpo → dividir.

## 6. Assinatura

Todo commit exige `Signed-off-by` (DCO). `git commit -s`.

```
Signed-off-by: Nome <email@exemplo.com>
```

Ao assinar, você declara ter direito de submeter o código sob a licença do projeto
(GPL-3.0-or-later + exceção de jogo, ver ADR 0005).

## 7. O que não aceitamos

- Código gerado sem auditoria ("gerado por IA, revisado depois").
- Novo alvo sem conformidade, mesmo que "funcione na minha máquina".
- Refatoração misturada com feature.
- `#ifdef` de plataforma no core.
- Dependência nova sem ADR.
- PR que muda schema sem migração.
