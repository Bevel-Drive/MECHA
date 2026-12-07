# ADR 0005 — Licenciamento: GPL-3.0 com exceção para jogos

**Status:** proposto — **bloqueia o primeiro contribuidor externo** · **Decisores:** dono do projeto

## Contexto
A intenção declarada é GPL-3.0. Três consequências precisam ser encaradas antes de publicar:

1. **Jogos linkados ao runtime GPLv3 herdam GPLv3.** Como o MECHA gera binários que embutem
   `mecha-core` e a RAL, todo jogo feito com MECHA teria que ser distribuído sob GPLv3 —
   incompatível com a maioria dos modelos comerciais de jogos independentes. Isso reduz a
   adoção drasticamente.
2. **SDKs proprietários são incompatíveis.** Linkar GPLv3 com SDK da Nintendo/Sony/Microsoft
   é vedado. O MECHA nunca poderá oficialmente suportar Switch/PS5/Xbox oficiais.
3. **Assets e ferramentas.** Assets do usuário não são afetados pelo GPL; ferramentas são.

## Decisão (proposta para aprovação)
Adotar **GPL-3.0-or-later** para todo o repositório, **acrescido** da *MECHA Game Exception*
(arquivo `LICENSE-EXCEPTION`), no espírito da *Classpath Exception* / *GCC Runtime Library
Exception*:

> "Como exceção especial, se você criar um binário executável combinando o MECHA com outros
> componentes independentes, e distribuir esse binário, os licenciantes do MECHA concedem
> permissão adicional para distribuir o binário resultante sob os termos de sua escolha,
> desde que (a) o código-fonte do MECHA permaneça sob GPL-3.0-or-later conforme requerido, e
> (b) a exceção não se aplique a porções do MECHA que sejam, por si, bibliotecas autônomas
> de propósito geral."

Alternativa, se preferir simplicidade a controle: `LGPL-3.0-or-later` no `src/core` + `src/ral`
e `GPL-3.0-or-later` em `src/build`, `src/tool`, `docs`, `schemas`.

Em ambos os casos: **nada de contribuição sem DCO/CLA**, e todo arquivo carrega
`SPDX-License-Identifier: GPL-3.0-or-later` no topo.

## Consequências
### Positivas
- Projeto continua open source e *copyleft* no código da framework.
- Jogos podem ser comerciais; o ecossistema cresce.
- Compatível com GPLv3 no núcleo; nenhum contribuidor perde direitos sobre suas contribuições.

### Negativas
- Exceção exige redação jurídica cuidadosa (revisão por advogado recomendada antes do
  primeiro release público).
- Forks podem usar a exceção — é o preço de ser GPL.
- SDKs fechados continuam fora, por decisão, não por acidente.

### Neutras
- O arquivo `LICENSE` do repositório é a GPLv3 canônica + `LICENSE-EXCEPTION` referenciada
  no README.

## Alternativas consideradas
| Alternativa | Motivo da rejeição (ou aceitação) |
|---|---|
| GPL-3.0 puro, sem exceção | jogos de usuários viram GPL; adoção comercial inviável |
| MIT/Apache-2.0 | contradiz a intenção declarada de usar GPL |
| MPL-2.0 | copyleft por arquivo; boa opção, mas menos alinhada ao desejo do autor |
| Domínio público / Unlicense | sem proteção contra apropriação fechada |

## Critério de revisão
Revisitar se um estúdio comercial pedir suporte oficial a SDK fechado (a resposta é "não,
por licença") ou se a comunidade pedir relicenciamento permissivo.
