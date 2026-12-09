# ADR 0005 — Licenciamento: GPLv3 + MECHA Game Exception

**Status:** **aceito** — opção 1 aprovada pelo dono do projeto em 2026-12-09
**Decisores:** dono do projeto (Bevel Drive) · **Specs afetadas:** `CONTRIBUTING.md`, `TRADEMARK.md`, headers de arquivo
**Pendência:** revisão da redação por advogado de PI antes do primeiro release público. Aprovar o texto não é aprovar a redação final; mudanças de redação exigem novo ADR e não retroagem.

---

## 1. O requisito

Palavras do dono do projeto:

> "Qualquer desenvolvimento sobre esse framework seja público, mas que os jogos possam ser
> comercializados normalmente."

Isso são **duas exigências simultâneas**, e elas apontam para licenças diferentes:

| Exigência | O que ela pede | Licença que atende |
|---|---|---|
| Framework público sempre | copyleft forte: modificação do framework volta para o público | GPL / AGPL / MPL |
| Jogos comercializáveis | o jogo não pode herdar o copyleft | permissiva / exceção / file-level |

GPL pura atende a primeira e **falha** a segunda. MIT atende a segunda e **falha** a primeira.

## 2. Por que GPLv3 pura inviabiliza jogos comerciais

Um jogo MECHA é código C que inclui `<mecha/*.h>` e linka `mecha-core` estaticamente. Pela
GPLv3, isso produz um *work based on the Program* (§5/§6). Consequência: o binário do jogo
teria de ser distribuído sob GPLv3, com código-fonte incluído. Nenhum estúdio comercial
aceita isso.

Não adianta argumentar "o jogo é output da ferramenta": o jogo não é *output* de um
compilador, é **código-fonte compilado junto** com o runtime. A analogia com bison/yacc
(que geram código com exceção) é justamente o que motiva a exceção.

## 3. As quatro opções avaliadas

| # | Opção | Framework mods públicas | Jogos fechados | Redação jurídica | Risco |
|---|---|---|---|---|---|
| 1 | **GPL-3.0-or-later + Game Exception** | ✅ forte (copyleft do framework inteiro) | ✅ | precisa (texto próprio) | redação imprecisa; precisa de disciplina de inbound |
| 2 | LGPL-3.0-or-later no runtime + GPL-3.0-or-later nas tools | ✅ forte | ⚠️ | não (licenças padrão) | §4 exige permitir **relinkagem**; em cartucho assinado isso é impraticável e contestável |
| 3 | MPL-2.0 em tudo | ⚠️ por arquivo | ✅ | não | quem quiser fechar o framework reescreve módulo a módulo em arquivos novos — o "copyleft de arquivo" tem esse furo estrutural |
| 4 | GPL-3.0-only + CLA + licença comercial | ✅ | ✅ | sim | contradiz "tudo público": exige vender exceção, não distribuir liberdade |

### Por que a 2 é uma armadilha

LGPL exige que o usuário possa **substituir** a biblioteca e religar. Em GBA/Genesis o jogo é
um binário único gravado em cartucho, assinado ou não; não existe "relinkar". Na prática os
projetos ignoram isso — o que significa que a licença é descumprida por padrão. Licença que
todo mundo viola é pior que licença nenhuma: ela não protege ninguém e assusta quem é sério.

### Por que a 3 (MPL) não é o que você pediu

MPL é copyleft **por arquivo**: se alguém modifica `src/core/mecha_scene.c`, precisa publicar
o `mecha_scene.c` modificado. Mas pode criar `scene_v2.c` novo, fechar, e migrar o projeto
para ele. Em 2 anos o framework fechou por substituição incremental. Tecnicamente legal,
tecnicamente contrário à sua intenção.

## 4. Decisão proposta: opção 1

**GPL-3.0-or-later + MECHA Game Exception 1.0.**

Precedentes que provam que o mecanismo funciona:

| Projeto | Exceção | Efeito |
|---|---|---|
| GCC | *GCC Runtime Library Exception* | programas compilados com GCC não são GPL |
| GNU Classpath / OpenJDK | *Classpath Exception* | programas Java não são GPL |
| Bison | *Bison Exception* | parsers gerados não são GPL |
| Linux | (nenhuma) | módulos proprietários são obra derivada — o oposto do seu caso |

A exceção é uma **permissão adicional sob §7 da GPLv3**. §7 permite *acrescentar permissões*,
nunca restrições. Isso impõe uma disciplina de redação: **nada de "não pode ser usado para
fazer um framework concorrente"** — restrição desse tipo é inválida. O que se pode fazer é
**limitar o escopo da permissão**: "esta permissão se aplica quando você combina o runtime
com módulos independentes para produzir um jogo". Fora desse escopo, vale a GPL pura.

## 5. As três condições que fazem a exceção funcionar

### 5.1 A fronteira precisa estar no texto, não na intenção

O maior risco de uma exceção de engine é a ambiguidade "o que é o jogo e o que é o framework".
Definido em `LICENSE-EXCEPTION` §1:

```
MECHA Runtime  = src/core/ + targets/*/ral/
MECHA Tools    = src/build/ + src/tool/ + src/lua/ + docs/ + formato .ads/.gds
Independentes  = código, assets e scripts do jogo
```

Sem essas definições, qualquer advogado adversário argumenta que o "jogo" inclui o runtime —
e a exceção evapora.

### 5.2 Todo detentor de copyright precisa outorgar

A exceção é outorgada **pelo detentor do copyright**. Se um contribuidor entra com "GPLv3" e
sem a exceção, o trabalho dele fica sem a permissão adicional, e um jogo que o inclua perde o
benefício.

Hoje você é o único detentor — é **agora** que isso se resolve, não depois do primeiro
contribuidor externo. Duas formas:

| Mecanismo | Como funciona | Custo |
|---|---|---|
| **DCO + inbound nomeado** | `CONTRIBUTING.md` diz "contribuições entram sob GPL-3.0-or-later WITH MECHA Game Exception"; `git commit -s` afirma o direito de submeter sob essa licença | zero fricção; é o modelo "inbound=outbound" |
| **CLA leve** | contribuidor assina outorga explícita da exceção | fricção; alguns devs recusam |

Recomendação: **DCO com inbound nomeado**, com a porta aberta para CLA se um dia houver
contribuição corporativa relevante. O DCO precisa citar a exceção explicitamente — não basta
"GPLv3".

### 5.3 Anti-tivoization (§6) precisa de uma permissão explícita

GPLv3 §6 exige "Installation Information" para *User Products*. Um jogo em console é
distribuído para um produto do usuário. Sem cláusula, poder-se-ia exigir que o estúdio
publicasse o necessário para instalar versões modificadas — inviável e indesejado.

A exceção inclui uma **permissão adicional** (não uma restrição) isentando o Jogo dessa
obrigação. É o ponto de redação mais delicado do documento inteiro.

## 6. Formato dos headers (SPDX)

A base é `GPL-3.0-or-later`; a exceção é referenciada por `AdditionRef-` (SPDX 3.0 — mecanismo
oficial para exceção customizada, confirmado na spec 3.0.1, anexo B).

```c
/* SPDX-FileCopyrightText: 2026 Bevel Drive */
/* SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0 */
```

**Caveat honesto:** `AdditionRef-` é SPDX 3.0; ferramentas que implementam só a gramática 2.3
(ScanCode, licensee em versões antigas) podem emitir aviso. Alternativa conservadora, aceita
por todo mundo: `SPDX-License-Identifier: GPL-3.0-or-later` e a exceção só em
`LICENSE-EXCEPTION`. Escolha uma e seja consistente; documente em `CONTRIBUTING.md`.

## 7. O que a licença **não** resolve

| Tema | Onde vive |
|---|---|
| Nome "MECHA" e logo | `TRADEMARK.md` — GPL não licencia marca; forks não podem se apresentar como oficiais |
| SDKs proprietários (Switch/PS5/Xbox) | incompatíveis com GPLv3 por definição; MECHA só suporta toolchains abertas. É decisão, não limitação. |
| Patentes | GPLv3 §11 concede licença de patente implícita; sem cláusula extra necessária |
| Assets e ROMs de usuários | não são cobertos pela GPL; o jogo é do autor |

## 8. Consequências

### Positivas
- Exigência do dono atendida nas duas pontas: framework sempre público, jogos vendáveis.
- Copyleft forte: quem melhorar o MECHA precisa publicar a melhoria.
- Compatível com GPLv3 (é GPLv3 + permissão), então projetos GPL podem usar MECHA.
- Precedente claro (GCC/Classpath) reduz risco de contestação.

### Negativas (aceitas)
- Exige redação própria e revisão jurídica antes do primeiro release.
- Exige disciplina de inbound em toda contribuição (DCO nomeando a exceção).
- Quem quiser um runtime totalmente permissivo não vai usar MECHA. É intencional.
- `AdditionRef-` ainda não é suportado por todo scanner SPDX.

## 9. Critério de revisão

Revisitar se: (a) um estúdio comercial relevante declarar que a exceção é insuficiente para o
modelo de negócio dele; (b) a FSF publicar uma exceção canônica de engine; (c) `AdditionRef-`
se mostrar problemático em ferramentas de auditoria — nesse caso trocar só o header, não a
licença.

## 10. Registro de aprovacao

Aprovado em 2026-12-09 pelo dono do projeto (Bevel Drive): **opcao 1**, `GPL-3.0-or-later`
+ MECHA Game Exception.

O que a aprovacao autoriza, e o que ela nao autoriza:

| Autoriza | Nao autoriza |
|---|---|
| Marcar este ADR como `aceito` | Considerar a redacao final |
| Adotar headers SPDX no repositorio | Prometer a excecao a terceiros em contrato |
| Publicar o repositorio com `LICENSE-EXCEPTION` | Fazer o primeiro release sem revisao juridica |
| Coletar contribuicoes sob inbound nomeado | Dispensar o DCO |

Pendencia de terceiro: registro do projeto em PI no INPI, sob o CNPJ da Bevel Drive.
Enquanto o registro nao existe, o direito autoral ja vale (e automatico desde a criacao),
mas a posicao contra terceiros fica mais fraca.

## 11. Aviso

Este documento é análise técnica de engenharia, não parecer jurídico. A redação de
`LICENSE-EXCEPTION` deve ser revisada por advogado de propriedade intelectual antes do
primeiro release público. O custo de uma revisão é ordens de magnitude menor que o de uma
exceção ambígua descoberta por um comprador em due diligence.
