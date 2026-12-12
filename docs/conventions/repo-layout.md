# Layout do repositório

## 1. Árvore

```
MECHA/
├── AGENTS.md                     regras para agentes de IA (não opcional)
├── README.md
├── LICENSE                       GPL-3.0 (ver ADR 0005 sobre runtime)
├── CONTRIBUTING.md
├── GOVERNANCE.md
├── SECURITY.md
├── CODE_OF_CONDUCT.md
├── ROADMAP.md
├── CHANGELOG.md
├── build.zig / build.zig.zon
│
├── docs/
│   ├── INDEX.md                      mapa de leitura + estado de implementacao
│   ├── 01-auditoria-de-viabilidade.md
│   ├── 02-arquitetura.md
│   ├── 03-glossario.md
│   ├── 04-como-a-estrutura-foi-definida.md    linhagem evidencia -> decisao
│   ├── adr/                      decisões imutáveis
│   ├── specs/                    contratos normativos (ads, gds, api, conformidade)
│   ├── conventions/              naming, estilos, layout, workflow de IA
│   └── plans/                    planos com kill criteria
│
├── src/
│   ├── core/                     C99 portátil. Nenhum include de plataforma.
│   │   ├── include/mecha/*.h     superfície pública
│   │   └── *.c
│   ├── build/                    Zig: model.zig (schema), capabilities.zig, abi_facts.zig,
│   │                             abi_report.zig, conformance.zig, loader.zig,
│   │                             emit/{schema,caps}.zig
│   ├── tool/                     Zig: png, quantize, tilepack, asset_format (host-only)
│   └── lua/                      bindings (opcional, capability-gated)
│
├── targets/
│   ├── STATUS.md                 gerado — matriz de estado dos alvos
│   ├── host/{mecha.ads, mecha.gds, ral/, games/}
│   ├── gba/{mecha.ads, mecha.gds, ral/, conform/}
│   └── genesis/{mecha.ads, mecha.gds, ral/, conform/}
│
├── tools/
│   ├── validate.zig              CLI: valida .ads/.gds + vocabulario de capabilities
│   ├── conform_compare.zig       compara relatorio da sonda de ABI com expected.zon
│   ├── schema.zig                CLI: emite JSON Schema para editores (build/schema/)
│   ├── caps.zig                  CLI: emite build/<family>/generated/mecha_caps.h
│   ├── conform.zig               CLI: runner de conformidade (nivel 1)
│   ├── assets.zig                CLI: PNG -> .mts no formato do alvo
│   ├── toolchains/registry.zig   familias de toolchain conhecidas
│   ├── lint-names/               verifica docs/conventions/naming.md
│   ├── lint-symbols/             verifica simbolos inventados
│   ├── lint-layers/              verifica direcao de dependencias
│   ├── lint-refs/                verifica caminhos citados que nao existem
│   └── migration/                migracao de schema
│
├── tests/
│   ├── assets/                   fixtures PNG versionadas + generate.zig + fixtures_test.zig
│   ├── golden/                   caps/ e conform/ (artefatos de referencia)
│   ├── unit/                     host, sem hardware (mecha_abi_contract.c)
│   ├── conformance/common/       sonda de ABI portatil (compila em qualquer alvo)
│   └── conformance/<target>/     transporte da sonda, roda no alvo/emulador
│
├── prompts/                      prompts de sistema e templates de tarefa
└── .github/workflows/            CI (matriz de alvos)
```

## 2. Regras de fronteira (verificadas por `tools/lint-layers`)

| De | Para | Permitido |
|---|---|---|
| `src/core` | `src/core` | ✅ |
| `src/core` | `src/ral/*` | ❌ (só via `mecha_ral` struct, declarada em core) |
| `src/core` | qualquer header de plataforma | ❌ |
| `src/ral/<alvo>` | `src/core/include/mecha/*` | ✅ |
| `src/ral/A` | `src/ral/B` | ❌ |
| `src/build`, `src/tool` | tudo (leitura) | ✅ |
| `targets/*/games` | `src/core/include/mecha/*` | ✅ |
| `targets/*/games` | `src/ral/*` | ❌ |

## 3. Artefatos e .gitignore

Nunca versionar: `build/`, `zig-out/`, `.zig-cache/`, `*.o`, `*.elf`, `*.map`, ROMs geradas.
Versionar: `.ads`, `.gds`, `linker scripts`, `expected.zon` de conformidade, assets-fonte.

## 4. Onde NÃO se coloca código

- `docs/` — só Markdown.
- `tools/` — só ferramentas de desenvolvimento, nunca runtime.
- Raiz — só os arquivos da §1. Script solto na raiz = PR rejeitado.
