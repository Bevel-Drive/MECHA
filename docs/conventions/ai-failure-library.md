# Biblioteca de falhas de IA

> Registro de erros **reais** cometidos no repositório, com a regra que os impediu de se
> repetir. Processo: `docs/conventions/ai-workflow.md` §5.
>
> Regra: só entra aqui o que aconteceu de verdade. Item hipotético não educa ninguém.

Formato:

```
## F-NNN — <título em uma linha>
- Sintoma:
- Causa raiz:
- Regra que faltava:
- O que impede a repetição:
- Detectado por:
```

---

## F-001 — `.gitignore` engoliu toda a documentação

- **Sintoma:** `git ls-files` retornou 20 arquivos quando existiam 55. Os 35 `.md` do
  projeto não foram versionados. O primeiro commit ficou só com código.
- **Causa raiz:** a regra `*.md` foi adicionada para excluir ROMs de Mega Drive (que usam a
  extensão `.md`) e capturou todo Markdown do repositório.
- **Regra que faltava:** "padrão de `.gitignore` que casa com extensão de documentação é
  proibido; ROMs ficam sempre em `build/`, que já é ignorado."
- **O que impede a repetição:** verificação de contagem de arquivos versionados
  (`git ls-files | wc -l` vs. `find -type f`) depois de todo commit inicial. A ser
  promovida a `tools/lint-tree`.
- **Detectado por:** contagem manual após o commit.

## F-002 — `typedef` e variável homônimas quebram em C (mas não em C++)

- **Sintoma:** `src/core/include/mecha/mecha_ral.h` não compilava:
  `error: redefinition of 'mecha_ral' as different kind of symbol`.
- **Causa raiz:** `typedef struct mecha_ral {...} mecha_ral;` seguido de
  `extern const mecha_ral mecha_ral;`. Em C, nomes de `typedef` e de objeto compartilham o
  mesmo *namespace* de identificadores comuns. Em C++ não — o que torna o erro invisível
  para quem só testa no compilador C++.
- **Regra que faltava:** "tag de struct e typedef de tipo têm sufixo distinto; o nome do
  tipo nunca é igual ao nome da instância."
- **O que impede a repetição:** `mecha_ral_t` (tipo) + `mecha_ral` (instância), com
  `MECHA_ABI_STATIC_ASSERT` e compilação em **C99 `-pedantic`** no CI, não em C++.
  Ver `coding-style-c.md` §7.
- **Detectado por:** compilar o header isolado com `cc -std=c99 -pedantic -Werror`.

## F-003 — YAML interpretou um identificador de ISA como inteiro

- **Sintoma:** `cpu[0].isa_profile: 68000 is not of type 'string'` na validação do
  `.ads` do Genesis.
- **Causa raiz:** YAML 1.2 sem quote resolve `68000` como número. O schema exigia string e
  rejeitou — comportamento correto do schema, erro do autor. **Formato ja substituido por
  ZON** (ADR 0008), onde `isa_profile = "68000"` e string por ser aspeado, e o tipo Zig
  rejeita numero sem ambiguidade de parser.
- **Regra que faltava:** "todo valor de `isa_profile` e `target_triple` é citado entre
  aspas, mesmo quando parece numérico."
- **O que impede a repetição:** o schema (já existente) + `tools/validate.zig` no CI. O erro
  só apareceu porque o validador roda antes do commit.
- **Detectado por:** `zig build validate`.

## F-004 — Documentação citando arquivo que não existe

- **Sintoma:** auditoria de referências cruzadas encontrou 40 caminhos citados em Markdown
  sem arquivo correspondente. Desses, 6 eram lacunas reais (`abi-probe.md`,
  `capability-vocabulary.json`, `ai-failure-library.md`, `expected.zon` ×2,
  `prompts/calibration/`).
- **Causa raiz:** o autor (IA) citou artefatos **planejados** na mesma forma que artefatos
  **existentes**, sem distinção visual.
- **Regra que faltava:** "artefato que ainda não existe é citado como `(planejado)` ou
  aparece na tabela de estado de implementação de `docs/INDEX.md` §3."
- **O que impede a repetição:** `docs/INDEX.md` §3 (estado honesto) + a auditoria de
  referências cruzadas, a ser promovida a `tools/lint-refs`.
- **Detectado por:** script de verificação de referências (ver `docs/INDEX.md` §3).

## F-005 — Exemplo de spec que nao era copiavel

- **Sintoma:** em `gds-spec.md`, o exemplo de `entry_layout` usava
  `[priority:2, palette:2, …]`, que não é YAML válido nem JSON. Quem copiasse o exemplo
  produziria um arquivo quebrado.
- **Causa raiz:** exemplo escrito "de cabeça" para ilustrar bits, sem ser copiável.
- **Regra que faltava:** "todo bloco de exemplo em spec deve ser copiável e válido contra o
  schema."
- **O que impede a repetição:** exemplos de spec vivem em `targets/*/mecha.ads|gds` (que o
  CI valida). Blocos inline são marcados `// ilustrativo, não copiável` quando não forem.
- **Detectado por:** revisão ao converter o exemplo em campo real do schema.

## F-006 — `expected.zon` copiado da saída da sonda

- **Sintoma (quase):** ao escrever a sonda, a tentação foi rodar e colar os valores no
  `expected.zon`. Isso tornaria o teste tautológico — ele passaria sempre, inclusive se a
  ABI mudasse.
- **Causa raiz:** copiar a saída é o caminho de menor esforço e produz um teste verde
  imediato.
- **Regra que faltava:** "`expected.zon` é derivado da **spec**, com `declared_by`
  apontando para ela. Copiar a saída da sonda é proibido."
- **O que impede a repetição:** campo obrigatório `declared_by` em `expected.zon` +
  item explícito no checklist de `abi-probe.md` §5 + trava 3.
- **Detectado por:** revisão de processo antes de cometer.

---

## F-007 — Python introduzido sem estar na stack do projeto

- **Sintoma:** `tools/validate.py` e `tools/conform_compare.py` existiam no repositorio, com
  `pyyaml` e `jsonschema` como dependencias de CI. Nenhum foi pedido; a stack declarada e
  C, Zig, Lua e Assembly.
- **Causa raiz:** o agente escolheu a ferramenta mais rapida para *si* (biblioteca pronta de
  JSON Schema e YAML em Python) sem consultar a premissa de stack. O resultado "funcionava",
  o que e exatamente o que torna o erro perigoso: ele nao falha, ele se propaga.
- **Regra que faltava:** "a stack e fechada; linguagem fora dela e falha de build, nao
  questao de estilo."
- **O que impede a repeticao:** `zig build no-python` + job `stack` na CI que varre `.py`,
  `.rb`, `.js`, `.ts`, `.go`, `.rs`; ADR 0008; e a regra 9 em `AGENTS.md` §1. A solucao
  correta era Zig desde o inicio, e ela **reduziu** o projeto: um parser a menos (YAML), um
  schema a menos (JSON Schema), duas dependencias a menos.
- **Detectado por:** revisao do dono do projeto.
- **Licao:** conveniencia do agente nao e requisito do projeto. Quando a stack esta definida,
  a pergunta nunca e "qual a melhor ferramenta?", e "qual a melhor ferramenta **dentro da
  stack**?".

## F-008 — `.gitignore` com `build/` escondeu todo o codigo do build

- **Sintoma:** o CI no GitHub falhou na primeira execucao com
  `unable to load "mecha_build.zig": FileNotFound`. O repositorio publicado nao tinha
  `src/build/` — nem `model.zig`, nem `resolver.zig`, nem o validador.
- **Causa raiz:** a regra `build/` do `.gitignore` **nao esta ancorada**: casa com qualquer
  diretorio chamado `build` em qualquer nivel, incluindo `src/build/`. Localmente tudo
  funcionava porque os arquivos existiam no disco; o `git` simplesmente nunca os viu.
- **Regra que faltava:** "padrao de `.gitignore` que casa com nome de diretorio de codigo
  precisa de ancora de raiz (`/build/`)."
- **O que impede a repeticao:** padroes ancorados + job `stack` que compara disco com
  `git ls-files` para `*.zig`, `*.c`, `*.h`, `*.S` e `*.zon`.
- **Detectado por:** CI do repositorio remoto, no primeiro push. **Nao** pela suite local,
  que roda no disco e nao no que foi versionado.
- **Licao:** suite local verde nao prova nada sobre o conteudo do repositorio. E preciso um
  teste que olhe o que o git realmente tem.

## Estatística

| Origem | Quantidade |
|---|---|
| Erro de compilação pego pelo CI local | 2 |
| Erro de validação de schema | 1 |
| Erro de documentação (referência/exemplo) | 2 |
| Erro de processo evitado em revisão | 1 |
| Violacao de premissa de stack (F-007) | 1 |
| Arquivo de codigo fora do git (F-008) | 1 |

Nenhum desses erros chegou a `main` em estado quebrado — o que e o argumento a favor das
travas: **validador + compilacao `-pedantic` + auditoria de referencias** pegam a maior parte
do slop antes do commit.

F-007 e a excecao desconfortavel: nao foi pego por nenhuma trava automatica. Foi pego por
uma pessoa lendo o repositorio. Por isso a trava `no-python` passou a existir — premissa de
projeto sem verificacao automatica e premissa que vai ser violada de novo.
