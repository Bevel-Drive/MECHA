# ADR 0006 — Falha de capacidade é erro de build, nunca degradação silenciosa

**Status:** aceito · **Specs afetadas:** `gds-spec.md`, `portable-api.md` §1

## Contexto
Todo framework multiplataforma enfrenta o mesmo dilema: um jogo usa recurso que o alvo não
tem (20 sprites na mesma linha, blending alfa, rotação de plano). As saídas usuais são:

- compilar e degradar em runtime (sprite some, blending vira dithered) — o jogo fica
  "funcionando" com bug visual em 1 dos 6 alvos, descoberto tarde;
- degradar em build com aviso no log — o aviso é ignorado;
- recusar o build — doloroso no começo, correto sempre.

## Decisão
O build **recusa** quando o `render_profile` do jogo não é satisfeito pelo `.gds` do alvo.
A mensagem nomeia: capability, valor exigido, valor disponível, e o caminho do campo no
arquivo. Degradação só existe se o **jogo** a declarar explicitamente:

```c
MECHA_DEGRADE_ALLOW(MECHA_CAP_VIDEO_ALPHA_BLEND, /*para*/ MECHA_BLEND_BAYER_4X4);
```

## Consequências
### Positivas
- "Funciona em 6 alvos" volta a significar o mesmo comportamento em 6 alvos.
- O limite de hardware vira informação de design, não surpresa de QA.
- A IA não pode "resolver" um conflito de capability inventando um fallback.

### Negativas
- Curva inicial mais dura: o primeiro build para GBA falha por motivo real.
- Jogos muito ambiciosos precisam de perfil por alvo (`profiles: {gba: retro_tile_min}`),
  o que é trabalho extra — trabalho legítimo.
- Requer vocabulário de capability bem mantido (`schemas/capability-vocabulary.json`).

## Alternativas consideradas
| Alternativa | Motivo da rejeição |
|---|---|
| Degradação automática | gera bugs visuais silenciosos e não testáveis |
| Aviso no build | ignorado na prática |
| Detecção em runtime | impossível em alvos sem `assert`/log confiável |

## Critério de revisão
Se >30% dos jogos de exemplo precisarem de `MECHA_DEGRADE_ALLOW` para o alvo mais comum,
o vocabulário de capabilities está mal desenhado (granularidade errada), não a regra.
