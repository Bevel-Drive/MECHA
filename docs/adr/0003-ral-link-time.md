# ADR 0003 — RAL estática em link-time

**Status:** aceito · **Specs afetadas:** `portable-api.md`, `02-arquitetura.md` §3

## Contexto
Framework portátil precisa de indireção entre código comum e específico de hardware. As
opções usuais são vtables de runtime (overhead, RAM) ou `#ifdef` (não escala, viola ADR 0002).

Alvos restritos: Genesis tem 64 KiB de RAM total; NES tem 2 KiB. Um ponteiro de função por
operação de vídeo custa RAM e ciclos, e impede inlining.

## Decisão
A interface é uma `mecha_ral_t` de ponteiros de função **const**, com exatamente uma
definição por alvo, resolvida em link-time. Onde o compilador tem LTO/inlining, o custo cai
a zero. Alvos apertados podem usar `static inline` geradas por `mecha_caps.h` que chamam
símbolos fixos, sem ponteiro algum.

## Consequências
### Positivas
- Um alvo = um conjunto de arquivos + uma struct preenchida. Adicionar alvo não toca o core.
- Testável: a RAL pode ser substituída por uma implementação falsa no host para testes.
- Zero alocação, zero registro em runtime.

### Negativas
- Não há seleção de backend em runtime (não se escolhe "Vulkan vs OpenGL" em execução).
  Aceito: o `.ads` é a escolha.
- Um alvo por binário; multi-alvo = multi-build (desejado).
- Erros de preenchimento são de link-time, com mensagem menos amigável; mitigado por
  `MECHA_RAL_REQUIRED` que gera erro nomeado.

## Alternativas consideradas
| Alternativa | Motivo da rejeição |
|---|---|
| vtable dinâmica com registro | RAM e ciclos preciosos; permite estado inválido |
| `#ifdef` por plataforma | viola ADR 0002 |
| Funções fracas (`__attribute__((weak))`) | falha silenciosa em link; difícil de auditar |

## Critério de revisão
Se um alvo precisar de dois backends no mesmo binário (ex.: GBA com cartucho acelerador),
introduzir segundo nível de indireção **apenas** nesse alvo, sem mudar o core.
