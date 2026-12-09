# Política de marca — MECHA

> A licença do código (GPL-3.0-or-later + MECHA Game Exception) **não licencia o nome**.
> Este documento define o que você pode e não pode fazer com a marca, sem ambiguidade.

Titular: **Bevel Drive** · Contato: `bruno@beveldrive.com.br`

## 1. O que a licença cobre e o que ela não cobre

| Item | Regido por |
|---|---|
| Código-fonte, specs, esquema `.ads`/`.gds` | `LICENSE` + `LICENSE-EXCEPTION` (GPLv3 + exceção) |
| Nome "MECHA", logotipo, identidade visual | **Este documento** |
| Jogos feitos com MECHA | do autor do jogo; ver `LICENSE-EXCEPTION` §2 |

Você pode fazer tudo que a GPL permite com o código. Nada aqui restringe direitos autorais
que a licença já concedeu — este documento trata apenas de **marca**, que a GPL não cobre.

## 2. Permitido sem pedir permissão

- **Referência factual**: "feito com MECHA", "usa MECHA", "MECHA é um framework de…" em README,
  site, loja, apresentação, artigo ou vídeo.
- **Fork com nome próprio.** Você pode forkar o código sob qualquer nome. Descreva como
  "fork de MECHA" ou "baseado em MECHA" — é obrigatório deixar claro que não é o projeto
  original.
- **Uso em ensino e pesquisa**, incluindo material didático que cite o nome.
- **Nome do pacote** em gerenciador de pacotes, desde que não sugira ser oficial
  (ex.: `mecha-tools-extra`, não `mecha-oficial`).

## 3. "MECHA-compatible" — a marca como certificação

O MECHA tem uma suíte de conformidade executável (`docs/specs/conformance.md`). Por isso a
marca pode significar algo verificável:

> Você pode dizer que um alvo, ferramenta ou port é **"MECHA-compatible"** se, e somente se,
> passar a suíte de conformidade do nível 2 no alvo declarado, com o relatório versionado no
> seu repositório.

Requisitos:

1. Relatório de conformidade reprodutível (`report.zon` + comando de execução no README).
2. O alvo declara o `pipeline_model` e as capabilities reais — sem esconder `absent[]`.
3. Você mantém a conformidade verde no seu CI.

Se a conformidade quebrar, você para de usar o selo. Sem isso, "MECHA-compatible" é alegação
sem conteúdo, e passa a ser uso indevido.

## 4. Proibido

| Uso | Por quê |
|---|---|
| Chamar seu fork de "MECHA" ou de "MECHA Engine" | confusão de origem; a marca identifica um projeto |
| Usar logotipo/identidade visual sem autorização escrita | idem |
| Sugerir endosso, patrocínio ou afiliação à Bevel Drive | falsa associação |
| Registrar domínio, pacote ou conta com o nome em posição de destaque sem autorização | captura de marca |
| Usar o nome em produto comercial de terceiro como parte do nome do produto | ex.: "MECHA Studio Pro" |
| Se apresentar como MECHA oficial em loja de aplicativos ou console | confusão de origem |

Não é proibido vender jogo feito com MECHA. A restrição é sobre **identidade do projeto**,
não sobre o jogo, e não sobre o preço.

## 5. Como nomear um fork

```
✅  "Nebula Engine — fork de MECHA"
✅  "baseado em MECHA (Bevel Drive)"
✅  "Mechanica"  (nome próprio, com nota de origem no README)
❌  "MECHA 2"          → sugere sucessão oficial
❌  "MECHA Engine"     → sugere ser o projeto
❌  "OpenMechanica-MECHA"  → usa a marca em posição de destaque
```

Regra prática: se alguém ler só o nome e concluir que é o projeto oficial, está errado.

## 6. Uso correto do nome

- Grafia: **MECHA**, sempre em maiúsculas, sem hífen. Não é acrônimo de nada que precise ser
  expandido em texto corrido; a expansão ("Modular Engine Containing Hundreds of
  Architectures") pode aparecer entre parênteses na primeira menção.
- Não usar em camelCase (`Mecha`) quando se refere ao projeto.
- Não flexionar como verbo.

## 7. Reportar uso indevido

Escreva para `bruno@beveldrive.com.br` com: URL, o que está sendo feito e por quê se encaixa
na §4. Respondemos em até 15 dias. A primeira resposta é sempre uma conversa — a maioria dos
casos é desconhecimento, não má-fé.

## 8. Transferência e sucessão

Se a titularidade da marca mudar (venda, reorganização societária), esta política continua
valendo para as versões já publicadas. Mudanças materiais nesta política exigem:
commit no repositório, entrada no `CHANGELOG.md` e aviso de 30 dias em `MECHA-DISCUSS`
(a definir) antes de vigorar para usos existentes.

---

*Este documento é política de marca, não aconselhamento jurídico. A redação deve ser revisada
junto com `LICENSE-EXCEPTION` pelo mesmo advogado de propriedade intelectual.*
