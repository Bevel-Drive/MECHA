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

## abi-report-duplica-layout-c
- Sintoma: `src/build/abi_report.zig` repete a tabela de 22 campos de
  `mecha_abi_probe.h` (nome, largura, offset). Se o struct C mudar, o Zig le posicoes erradas
  em silencio e a conformidade continua "passando".
- Arquivo(s): `src/build/abi_report.zig`, `tests/conformance/common/mecha_abi_probe.h`
- Spec relacionada: `docs/specs/abi-probe.md` §3
- Impacto: e exatamente a "segunda fonte de verdade" que o projeto proibe (ADR 0008).
- Resolver: gerar a tabela do header C, ou um teste que compare `sizeof`/`offsetof` de cada
  campo nos dois lados (sonda ja mede alguns; faltam os 22).
- Detectado em: revisao 2026-12.

## size-t-divergente-no-mesmo-hardware
- Sintoma: `mecha.host` declara 16 GiB de RAM (size_t 64 bits); `mecha.host_soft`, mesma
  maquina, declara 1 GiB (size_t 32 bits).
- Arquivo(s): `targets/host/mecha.ads`, `targets/host_soft/mecha.ads`
- Spec relacionada: `docs/specs/abi-spec.md` R4
- Impacto: o mesmo hardware produz duas ABIs de fonte diferentes. Codigo que compila para um
  pode nao compilar para o outro sem motivo real.
- Resolver: alinhar o tamanho de RAM declarado, ou justificar (o host e alvo de referencia,
  o host_soft e alvo de CI com orcamento fechado).
- Detectado em: revisao 2026-12.

## heap-declarado-sem-alocador
- Sintoma: `host_soft` declara `memory.heap.policy = first_fit`, e o caps emite
  `MECHA_ABI_HAS_HEAP 1`, mas `mecha_alloc` nao existe.
- Arquivo(s): `targets/host_soft/mecha.ads`, `src/core/`
- Spec relacionada: `docs/specs/portable-api.md` §5
- Impacto: capability declarada sem implementacao. Codigo que confiar no macro nao linka.
- Resolver: implementar a arena de `mecha_alloc` ou mudar o `.ads` para `policy: none`
  enquanto nao existir.
- Detectado em: revisao 2026-12.

## delta-time-ausente-na-api
- Sintoma: a API portatil so expoe `mecha_core_frame_count()`. Nao ha tempo de frame.
- Arquivo(s): `src/core/include/mecha/core.h`, `docs/specs/portable-api.md`
- Spec relacionada: `docs/specs/gds-spec.md` §3.1 (`refresh_hz`)
- Impacto: jogos hardcodam velocidade por frame. O proprio projeto documenta que 59,9227 nao
  e 60 (doc 05) — e a API nao da ferramenta para lidar com isso.
- Resolver: `mecha_core_delta_ms_q16()` derivado de `refresh_hz` do `.gds`, ou fixed-step.
- Detectado em: revisao 2026-12.

## prioridade-de-sprite-ignorada
- Sintoma: o `.gds` declara `priority` nos `sprites.attributes`, a RAL desenha na ordem de
  submissao.
- Arquivo(s): `targets/host_soft/ral/ral.c`
- Spec relacionada: `docs/specs/gds-spec.md` §3.5
- Impacto: sprite com prioridade maior pode ser coberto. Funciona no demo, quebra em jogo.
- Resolver: ordenar por `priority` antes de compor (estavel, para determinismo).
- Detectado em: revisao 2026-12.

## doc02-promete-core-que-nao-existe
- Sintoma: `docs/02-arquitetura.md` diz que o core faz "matematica, ECS, cena, render
  commands, input abstrato, audio abstrato". O core tem 103 linhas e faz init/frame/input
  + despacho de tiles.
- Arquivo(s): `docs/02-arquitetura.md` linha 22
- Impacto: quem le a arquitetura espera uma engine; o repositorio entrega um contrato.
- Resolver: reescrever a linha como aspiracao explicita, ou marcar o que existe.
- Detectado em: revisao 2026-12.
