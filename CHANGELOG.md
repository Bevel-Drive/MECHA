# Changelog

Formato: [Keep a Changelog](https://keepachangelog.com/pt-BR/1.1.0/).
Versionamento: [SemVer](https://semver.org/lang/pt-BR/), com a ressalva de que
**schemas têm versão própria** (`mecha.ads/1`, `mecha.gds/1`).

## [Não lançado]

### Adicionado
- `docs/01-auditoria-de-viabilidade.md` — auditoria técnica com veredito, riscos e kill
  criteria.
- `docs/02-arquitetura.md` — camadas L0–L6, contrato da RAL, resolução de capabilities.
- `docs/03-glossario.md` — vocabulário normativo.
- `src/build/model.zig` e `src/build/model.zig`.
- Alvos de exemplo: `host` (rasterizer_programmable), `gba` (tile_sprite_scanline),
  `genesis` (tile_sprite_scanline, 68000+Z80).
- `docs/specs/` — ads, gds, API portátil, conformidade.
- `docs/conventions/` — naming, estilo C, estilo Zig, layout, workflow de IA.
- `docs/adr/` 0001–0006.
- `docs/plans/3-semanas.md`.
- `AGENTS.md`, `prompts/` (escrita, auditoria, template de tarefa).
- `tools/validate.zig` — validador bootstrap (será substituído por `src/build/schema.zig`).
- `docs/specs/abi-spec.md` — MSL `mecha.abi/1`: 14 regras de ABI de fonte, sonda de ABI,
  separação entre ABI binária (verificada) e ABI de fonte (normatizada).
- `docs/specs/build-plan.md` — contrato do `ToolchainPlan` e derivação a partir do `.ads`.
- `docs/adr/0007-gerar-build-nao-implementar.md` — gerar build, não implementar build system.
- `src/core/include/mecha/mecha_abi.h` — regras MSL verificáveis em compile-time.
- `targets/{host,gba}/generated/mecha_caps.h` — exemplo da saída do gerador.
- `tests/unit/mecha_abi_contract.c` — contrato MSL; compila em host e em
  `thumb-freestanding-eabi` sem `#ifdef`.
- `docs/INDEX.md` — mapa de leitura por papel + **estado honesto de implementacao**
  (o que existe, o que e bootstrap, o que e planejado).
- `docs/04-como-a-estrutura-foi-definida.md` — linhagem pergunta → evidencia → decisao →
  artefato; as 3 reversoes de opiniao; as 7 questoes ainda abertas.
- `docs/specs/abi-probe.md` — spec da sonda de ABI: relatorio de 40 bytes, transporte por
  alvo, formato do `expected.zon`, o que prova e o que **nao** prova.
- `docs/specs/abi-m68k-bare.md` — ABI binaria declarada do Genesis, com nivel de confianca
  por afirmacao (✅ confirmado / 🧪 provisorio / ❓ desconhecido).
- `src/build/capabilities.zig` — vocabulario fechado, 23 capabilities, cada uma com
  teste de conformidade obrigatorio (torna o ADR 0006 executavel).
- `tests/conformance/common/mecha_abi_probe.{h,c}` + `mecha_abi_probe_extern.c` — sonda
  portatil; compila em host e em `thumb-freestanding-eabi`.
- `tests/conformance/host/abi_probe_host.c`, `targets/genesis/conform/abi_probe.c`,
  `targets/{host,genesis}/conform/expected.zon`.
- `tools/conform_compare.zig` — compara relatorio binario com `expected.zon`, deduz a
  endianness pelo magic (o relatorio nao pode depender do campo que ele mede).
- `docs/conventions/ai-failure-library.md` — 6 falhas reais do proprio repositorio, com a
  regra que impede a repeticao.
- `prompts/calibration/` — bateria de tarefas com resposta correta conhecida; C-001 mede se
  o prompt impede a IA de inventar hardware.

### Adicionado (semana 1)
- `docs/06-anatomia.md` — tour guiado do dado: 9 paradas do `.ads` ao pixel, a pergunta
  que cada arquivo responde, o mapa "quero mudar X, onde toco?", e 3 exercícios de leitura.
- `docs/05-por-que-assim.md` — guia de ensino do projeto: as cinco armadilhas que matam
  projetos deste tipo, a decisão que escapa de cada uma, a fronteira dado×código, as três
  perguntas de defesa e o teste de quatro perguntas para propostas novas.

- **Licença adotada:** GPL-3.0-or-later + MECHA Game Exception 1.0 (ADR 0005 aceito).
  Framework copyleft; jogos podem ser comerciais.
- `TRADEMARK.md` — política de marca, incluindo o selo "MECHA-compatible", que exige
  conformidade nível 2 verificável.
- `LICENSE-EXCEPTION` v1.0 — definições de fronteira (Runtime / Tools / Independentes),
  grant, condições e permissão adicional de Installation Information.
- Headers SPDX na expressão
  `GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0` em todos os
  `.c/.h/.S/.zig/.lua/.ads/.gds`; o job `licenses` falha sem header.
- `CONTRIBUTING.md` §6 reescrito: inbound nomeado, DCO, header obrigatório, marca.
- `docs/conventions/git-workflow.md` + `.gitattributes` + `.github/workflows/mirror.yml` —
  topologia GitHub (central) / Codeberg (espelho), push duplo, politica de autoria e
  espelhamento continuo.

- `docs/plans/roadmap-senior.md` — 9 tarefas de 1+ semana, grafo de dependencias,
  criterio de aceitacao comum e sinais de slop por tarefa.
- `prompts/codex/S1..S4` — prompts prontos para agentes externos (caps, conformidade,
  RAL host, pipeline de assets), cada um com lista fechada de arquivos e checklist de
  auditoria.

- `src/build/plan.zig` + `src/build/resolver.zig` + `tools/plan.zig` — `zig build plan
  -Dtarget-id=<id> [-Dprofile=...]` resolve `.ads`+`.gds` em `ToolchainPlan` e imprime ZON.
  Resolver e funcao pura (sem filesystem/PATH/glob); 4 invariantes verificadas antes de
  emitir; `caps_hash` FNV-1a deterministico. 6 testes.
- `src/build/mecha_build.zig` — raiz do modulo `mecha_build`, para que nenhum arquivo
  pertenca a dois modulos.

- **API portatil + jogo de referencia (S3b):** `mecha/core.h` (init, frames, input, quit)
  e `mecha/tile.h` (tileset, paleta, mapa, scroll, sprite) sobre a RAL. O nucleo
  (`src/core/mecha_core.c`, `mecha_tile.c`) compila em `thumb-freestanding-eabi` sem
  referenciar libc. `targets/host_soft/games/bounce.c` e um jogo freestanding que usa so
  a API portatil; `driver.c` e o unico arquivo com stdio. Caps passa a emitir
  `MECHA_PLANE_*`, `MECHA_VRAM_SLOT_*` e `MECHA_HAS_TILE_PIPELINE` do `.gds`.
- **RAL host_soft (S3, parte 2):** `targets/host_soft/ral/` implementa `mecha_ral_t`
  inteiro em software: composicao de 2 planos de tiles com scroll e flip, sprites com
  transparencia, paleta 256, contador de frame e input sintetico deterministico. Sem GPU,
  sem display, sem dependencia externa — roda em CI. `targets/host_soft/conform/level1.c`
  exercita o contrato por 120 frames e imprime hashes; a CI compara duas execucoes.
- **Pipeline de assets (S4):** `src/tool/{png,quantize,tilepack,asset_format}.zig` +
  `tools/assets.zig`. `zig build assets -Dassets-dir=<dir>` empacota PNGs em `.mts`
  (planar ou chunky, conforme o `.gds`), com quantizacao inteira (sem `float`, MSL R12) e
  checksum no artefato. Fixtures PNG versionadas em `tests/assets/`, validadas por `file`
  e por `tests/assets/fixtures_test.zig`. Formato em `docs/specs/asset-format.md`.
- `src/build/conformance.zig` + `tools/conform.zig` — `zig build conform` roda a suite de
  nivel 1 do alvo, grava `build/<family>/conform/report.zon` com **checksum** e compara com
  `targets/<family>/conform/cases.zon`. Regime `native` (consome a sonda) e `emulator`
  (nivel 2, recusa explicitamente). Testado nos dois sentidos: falha quando `cases.zon` e
  adulterado.
- `src/build/abi_report.zig` — parser e comparador do relatorio binario de 40 bytes da
  sonda de ABI, extraido para ser compartilhado por `conform_compare` e pelo runner.
- `src/build/loader.zig` — carregamento + validacao de alvo, para nao haver quatro copias.
- `src/build/emit/caps.zig` + `src/build/abi_facts.zig` + `tools/caps.zig` — `zig build caps`
  deriva `mecha_caps.h` do `.ads`/`.gds`: fatos de ABI, pipeline, vídeo, memória e as
  macros `MECHA_HAS_*` do vocabulário fechado. Determinístico, com 3 goldens em
  `tests/golden/caps/`, compilando em x86-64 e ARM Thumb. Substitui os headers manuais.
- `src/build/emit/schema.zig` + `tools/schema.zig` — `zig build schema` emite JSON Schema
  a partir do modelo Zig, em `build/schema/` (ignorado pelo git). Devolve o autocomplete de
  editor sem reintroduzir uma segunda fonte de verdade. 4 testes: JSON valido, enum fechado,
  opcional aceita null, emissao deterministica.
- `pub const required` em `Ads` e `Gds`: lista explicita dos campos obrigatorios, consumida
  pelo emissor.
- CI: job `schema` falha se a emissao nao for deterministica.

### Alterado
- **Removido todo o Python do projeto.** `tools/validate.py` e `tools/conform_compare.py` foram
  reescritos em Zig (`tools/validate.zig`, `tools/conform_compare.zig`), com a logica em
  `src/build/model.zig` e `src/build/capabilities.zig`. `zig build no-python` falha se
  qualquer `.py` reaparecer. Ver ADR 0008.
- **`.ads` e `.gds` passam de YAML para ZON** (`std.zon`). Enderecos hexadecimais e
  comentarios preservados; parser na biblioteca padrao do Zig; zero dependencia externa.
- **JSON Schema removido.** O schema agora sao os tipos de `src/build/model.zig` (fonte
  unica). Os quatro arquivos `schemas/*.json` foram apagados; `expected.json` virou
  `expected.zon`.
- `build.zig` + `build.zig.zon` (Zig 0.17.1): passos `validate`, `test`, `no-python`,
  `check`.
- `tools/validate.zig` passa a validar também o vocabulário de capabilities (ids duplicados,
  domínio inválido, capability sem teste).
- `toolchain.source_abi` passa a ser obrigatório no schema `mecha.ads/1` (campo novo;
  os três alvos do repositório foram atualizados). `toolchain.abi` agora documenta
  explicitamente que é a ABI **binária**.

### Pendente
- Validador em Zig, `ToolchainPlan`, gerador `mecha_caps.h`.
- RAL host, RAL gba, RAL genesis.
- `LICENSE-EXCEPTION` (aguarda decisão do ADR 0005).
