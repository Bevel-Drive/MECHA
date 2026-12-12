# Backlog de problemas fora de escopo

> Regra (`AGENTS.md` §5): o agente **não conserta** o que está fora da tarefa. Ele registra
> aqui e segue. Revisão semanal move itens para issues.

Formato:

```
## <id curto>
- Sintoma:
- Arquivo(s):
- Spec relacionada:
- Impacto:
- Detectado em:
```

---

## exemplo-formato-nao-apagar
- Sintoma: descricao objetiva do que esta errado
- Arquivo(s): `src/...:LINHA`
- Spec relacionada: `docs/specs/... §...`
- Impacto: o que quebra, para quem, quando
- Detectado em: `PR #0` / sessao de auditoria

## emitter-deve-compilar-alvo
- Sintoma: `targets/host_soft` e compilado por uma receita de `cc` escrita no
  `.github/workflows/ci.yml`, com flags duplicadas do `.ads`.
- Arquivo(s): `.github/workflows/ci.yml` (job `host-soft`)
- Spec relacionada: `docs/specs/build-plan.md`, `docs/adr/0007-gerar-build-nao-implementar.md`
- Impacto: as flags vivem em dois lugares; se o `.ads` mudar, a CI nao acompanha. Violacao
  direta da regra "nenhum flag de compilador hardcoded fora do `.ads`".
- Resolver: implementar o emissor `direct`/`ninja` do `ToolchainPlan`. Fecha junto com S6.
- Detectado em: S3 (primeira RAL), 2026-12-12.

## host-sem-caminho-gpu
- Sintoma: `mecha.host` declara `rasterizer_programmable` mas nao tem RAL; a maquina de
  desenvolvimento nao tem SDL3 nem cmake, e CI com GPU e fragil.
- Arquivo(s): `targets/host/mecha.gds`
- Spec relacionada: `docs/specs/gds-spec.md` §2
- Impacto: o alvo "moderno" de referencia fica sem implementacao; o caminho tile
  e coberto por `mecha.host_soft`.
- Resolver: empacotar SDL3 no bootstrap do build ou trocar o alvo de referencia por
  `framebuffer_chunky` e mover GPU para um alvo separado.
- Detectado em: S3, 2026-12-12.

## mapa-de-16-bits-na-api-portatil
- Sintoma: `mecha_tile_map_load` recebe `const uint16_t *`, assumindo `entry_bits == 16`.
- Arquivo(s): `src/core/include/mecha/tile.h`
- Spec relacionada: `docs/specs/portable-api.md` §4, `docs/specs/gds-spec.md` §3.4
- Impacto: alvo com `planes[].entry_bits` diferente de 16 nao tem API portatil (todos os
  alvos atuais usam 16, entao nada quebra hoje). O gerador de caps nao emite `entry_bits`.
- Resolver: emitir `MECHA_PLANE_ENTRY_BITS` em mecha_caps.h e expor variante tipada, ou
  trocar a assinatura para `const void *` + validacao em build.
- Detectado em: S3b, 2026-12-12.
