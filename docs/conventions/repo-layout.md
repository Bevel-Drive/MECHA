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
│   ├── 01-auditoria-de-viabilidade.md
│   ├── 02-arquitetura.md
│   ├── 03-glossario.md
│   ├── adr/                      decisões imutáveis
│   ├── specs/                    contratos normativos (ads, gds, api, conformidade)
│   ├── conventions/              naming, estilos, layout, workflow de IA
│   └── plans/                    planos com kill criteria
│
├── schemas/
│   ├── mecha-ads-1.schema.json
│   ├── mecha-gds-1.schema.json
│   └── capability-vocabulary.json    vocabulário fechado de capabilities
│
├── src/
│   ├── core/                     C99 portátil. Nenhum include de plataforma.
│   │   ├── include/mecha/*.h     superfície pública
│   │   └── *.c
│   ├── build/                    Zig: resolver, generator, toolchain, constraints
│   ├── tool/                     Zig: assets, atlas, quantização, debug
│   └── lua/                      bindings (opcional, capability-gated)
│
├── targets/
│   ├── STATUS.md                 gerado — matriz de estado dos alvos
│   ├── host/{mecha.ads, mecha.gds, ral/, games/}
│   ├── gba/{mecha.ads, mecha.gds, ral/, conform/}
│   └── genesis/{mecha.ads, mecha.gds, ral/, conform/}
│
├── tools/
│   ├── toolchains/registry.zig   famílias de toolchain conhecidas
│   ├── lint-names/               verifica docs/conventions/naming.md
│   ├── lint-symbols/             verifica símbolos inventados
│   ├── lint-layers/              verifica direção de dependências
│   └── migration/                migração de schema
│
├── tests/
│   ├── unit/                     host, sem hardware
│   └── conformance/<target>/     roda no alvo/emulador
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
Versionar: `.ads`, `.gds`, `linker scripts`, `expected.json` de conformidade, assets-fonte.

## 4. Onde NÃO se coloca código

- `docs/` — só Markdown.
- `tools/` — só ferramentas de desenvolvimento, nunca runtime.
- Raiz — só os arquivos da §1. Script solto na raiz = PR rejeitado.
