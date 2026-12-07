# ADR 0002 — Hardware como dado declarativo, não como `#ifdef`

**Status:** aceito · **Specs afetadas:** `ads-spec.md`. `gds-spec.md`

## Contexto
O padrão da indústria é `#ifdef PLATFORM_GBA` espalhado por engine, com números mágicos
(352×240, `0x06000000`, 96 sprites por linha) hardcoded. Consequências: impossível auditar
suporte, impossível testar um alvo sem comprar o hardware, e cada port reescreve a engine.

## Decisão
Todo fato de hardware vive em `.ads` (CPU, memória, barramento, toolchain, boot, artefatos)
e `.gds` (pipeline gráfico, planos, sprites, paleta, VRAM, efeitos ausentes), validados por
tipos Zig (`src/build/model.zig`). O `mecha-build` compila esses arquivos num `TargetProfile` tipado e gera
`mecha_caps.h` com macros `MECHA_HAS_*`. O core só enxerga as macros.

## Consequências
### Positivas
- Suporte a um alvo é auditável por diff de um arquivo ZON.
- A comunidade adiciona hardware sem tocar em código de engine.
- O mesmo binário de build valida restrições reais (memória, sprites/linha, VRAM).
- Documentação executável: o `.gds` do Genesis é a melhor doc de VDP do repo.

### Negativas
- Overhead de indireção de build (gerar e validar). Aceitável: segundos.
- Risco de o schema virar linguagem de programação — mitigado pela lista fechada de
  `constraints.check` e de `effects`.
- Um `.ads` errado é pior que um `#ifdef` errado; mitigado pela suíte de conformidade.

## Alternativas consideradas
| Alternativa | Motivo da rejeição |
|---|---|
| `#ifdef` + header de plataforma | estado atual da indústria, não escala |
| DSL embutida (ex.: Lua no build) | poder demais, impossível validar estaticamente |
| C header gerado à mão por alvo | deriva da fonte de verdade |

## Critério de revisão
Se em 6 meses nenhum alvo novo for adicionado via `.ads` sem alteração de código C de
engine, o modelo falhou — provavelmente por schema insuficiente, não por conceito.
