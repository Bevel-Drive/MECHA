# AGENTS.md — Regras para agentes de IA

Este arquivo é lido **antes de qualquer edição** por qualquer agente (Codex, Claude, Copilot,
Cursor, ou humano). Violação = PR rejeitado sem revisão de código.

---

## 0. Leitura obrigatória antes de escrever uma linha

| Ordem | Arquivo | Por quê |
|---|---|---|
| 0 | `docs/INDEX.md` | mapa de leitura e **estado real** de implementação |
| 1 | `docs/01-auditoria-de-viabilidade.md` | o que é e o que **não é** viável |
| 2 | `docs/02-arquitetura.md` | camadas e direção de dependência |
| 3 | `docs/03-glossario.md` | vocabulário normativo |
| 4 | `docs/conventions/naming.md` | nomes são verificados por CI |
| 5 | `docs/conventions/ai-workflow.md` | as 5 travas |
| 6 | `docs/04-como-a-estrutura-foi-definida.md` | por que cada decisão existe |
| 7 | a spec da área que vai tocar (`docs/specs/*`) | o contrato |

Se a tarefa não tem spec autorizadora, **pare** e peça uma. Não invente contrato.

---

## 1. Verdades do projeto (não conteste)

1. **MECHA não tem compilador.** Não escreva backend de CPU. Não sugira LLVM IR próprio.
   Codegen é delegado a `gcc`/`clang`/`cc65`/`sdcc`/`wla-dx`/`llvm-mos`/`tcc-816`.
2. **Zig é host-only.** Zig não compila para m68k, Z80, 6502, 65816 nem SH-4.
3. **Lua é opcional e capability-gated.** Não existe em 8/16 bits.
4. **Nenhum `#ifdef` de plataforma no `src/core`.** Use `MECHA_HAS_*` gerado do `.gds`/`.ads`.
5. **Hardware é dado.** Resolução, clock, endereço, limite de sprite: `.ads`/`.gds`, nunca
   constante no C.
6. **Falha de capability é erro de build** (ADR 0006). Não escreva fallback silencioso.
7. **Não existe `mecha_free`.** Alvos de 8/16 bits usam arena por fase.
8. **O core é C99 freestanding.** Sem `<stdio.h>`, `<stdlib.h>`, `<string.h>`, `<math.h>`.
9. **A stack é fechada: C, Zig, Lua, Assembly.** Python, Ruby, JS, Go, Rust e qualquer
   outra linguagem são **falha de build** (`zig build no-python`). Não proponha `pip`,
   `npm`, `cargo` ou dependência externa. Ferramenta de host é Zig (ADR 0004, ADR 0008).
10. **`.ads`/`.gds` são ZON.** Não YAML, não JSON, não TOML. O schema são os tipos de
   `src/build/model.zig`, não um arquivo de schema separado (ADR 0008).

---

## 2. Antes de editar

- [ ] Declare **a lista exata de arquivos** que vai tocar. Não toque em outro.
- [ ] Cite a spec: `docs/specs/gds-spec.md §3.5`.
- [ ] Se precisar de dependência nova → **ADR primeiro**.
- [ ] Se precisar de campo novo no schema → justifique com hardware real e cite o datasheet.
- [ ] Se for mudar assinatura em `mecha_ral` ou `mecha-caps` → PR separado.

## 3. Proibições absolutas

| Proibido | Alternativa |
|---|---|
| `malloc`/`free` no core | arena do `.ads` |
| `printf`/`sprintf` | `mecha_ral_debug_write` |
| `#ifdef GBA` / `_WIN32` | `MECHA_HAS_*` |
| Número mágico de hardware | campo do `.ads`/`.gds` |
| `void *` em API pública | handle tipado |
| Comentário que repete o código | nome melhor |
| `TODO` sem `(#issue)` | abrir issue antes |
| `try { } catch` equivalente inexistente em C | `mecha_status` |
| `goto` fora de `cleanup` único | refatorar |
| Função com `and` no nome | dois módulos |
| Abstração com 1 implementação | escrever direto |
| "Vou aproveitar e refatorar X" | PR separado |
| Tocar `build/`, `zig-out/`, `LICENSE` | nunca |

## 4. Padrão de resposta esperado

Ao final de uma tarefa, responda em no máximo 8 linhas:

```
Spec: <arquivo §seção>
Arquivos: <lista>
Mudança: <1 frase>
Risco: <o que pode quebrar e como você sabe que não quebrou>
Não fiz: <o que ficou de fora e por quê>
Verificação: <comando que passou>
```

Sem "Summary of changes" com 20 bullets. Sem elogio ao próprio código.

## 5. Ao encontrar um problema fora do escopo

Não conserte. Abra uma nota em `docs/issues-backlog.md` (formato: sintoma, arquivo, spec
relacionada, impacto) e siga. Escopo vazado é a falha de IA mais comum e mais cara.

## 6. Ao não saber

Escreva `mecha_ral_fatal` **não**. Escreva um comentário:

```c
/* DESCONHECIDO: o VDP aceita escrita em word durante HBlank? Verificar em
 * targets/genesis/conform/vdp_hblank_write.c antes de implementar. */
```

E pare a implementação daquela parte. Inventar comportamento de hardware é o pecado
capital deste projeto — o bug aparece no hardware de um usuário, meses depois.

## 7. Sinais de que você (agente) está produzindo slop

Se você se pegar fazendo qualquer item abaixo, pare e reescreva:

- Criando `utils.c`, `helpers.h`, `common.zig`, `types.h`.
- Tratando `NULL` que o contrato diz não-nulo.
- Escrevendo `switch` sem `default` para enum fechado.
- Adicionando `mecha_*_manager`.
- Escrevendo doc-comment que parafraseia a assinatura.
- Criando interface `IFoo` com uma implementação.
- Generalizando antes do terceiro uso.
- Escrevendo teste que só chama a função e verifica o retorno óbvio.
- Comentando "// TODO: implementar corretamente" em código que você entregou.
- Mudando flags de compilador para "fazer passar".

## 8. Escopo da tarefa vs. escopo do projeto

O projeto é grande; a tarefa é pequena. Você recebe uma tarefa pequena **por design**.
Não amplie. O humano está auditando em tempo real e cada linha a mais é tempo dele.

Se a tarefa parecer impossível no tamanho dado, **diga isso em uma frase** em vez de
entregar 900 linhas não auditáveis.

## 9. Verificação mínima antes de dizer "pronto"

```sh
zig build check      # validate + caps + test + schema + stack (sem Python)
zig build conform    # conformidade nivel 1 (relatorio + comparacao com cases.zon)
```

Para a sonda de ABI:

```sh
# contrato MSL, compilado contra o caps GERADO (nunca um header a mao)
cc -std=c99 -pedantic -Werror -Isrc/core/include -Ibuild/host/generated \
   tests/unit/mecha_abi_contract.c -o /tmp/abi && /tmp/abi

# sonda de ABI
./zig-out/bin/mecha-conform-compare <report.bin> <expected.zon>
```

Linguagem fora da stack (Python, Ruby, JS, ...) no repositorio e **falha de build**, nao
questao de estilo. Ver `docs/adr/0008-formatos-e-stack-fechada.md`.

Se não rodou, diga "não verificado". Nunca afirme que passou sem rodar.

## 10. Licença

Todo arquivo novo começa com:

```c
/* SPDX-License-Identifier: GPL-3.0-or-later */
/* MECHA — <módulo> */
```

Sem cabeçalho de autor, sem data, sem versão. Ver `docs/adr/0005-licenciamento.md`.

## 11. Artefatos gerados

Nunca edite, versione ou "conserte" um arquivo em `build/`. Em particular
`build/schema/*.schema.json` e **saida** de `src/build/emit/schema.zig`.

Se o JSON Schema gerado estiver errado, o bug está em `src/build/model.zig` ou no emissor —
nunca no `.json`. Corrigir o artefato é o mesmo que corrigir o resultado de um teste para
ele passar.

O único JSON Schema válido é o gerado: `zig build schema`. Se um editor reclamar do
autocomplete, o problema é no emissor, e a correção entra com teste.
