# Spec: `ToolchainPlan` — o contrato entre resolução e execução

Implementação: `src/build/plan.zig` · Norma: ADR 0007

## 1. Por que um plano explícito

O `ToolchainPlan` é a **única** saída do resolvedor e a **única** entrada do emissor. Nada
mais atravessa a fronteira. Consequências: é testável por snapshot, imprimível
(`--explain`), e permite trocar o backend (Zig direct / Ninja / Make) sem tocar no resolver.

## 2. Estrutura

```jsonc
{
  "plan_version": 1,
  "target": "sega.genesis",
  "profile": "release",
  "source_abi": "mecha.abi/1",
  "binary_abi": "mecha.m68k.bare.big_endian",
  "caps_hash": "sha256:9f2c…",        // hash de (.ads,.gds,plan) — reprodutibilidade

  "toolchain": {
    "family": "gcc",
    "programs": {
      "cc":      { "path": "/opt/m68k/bin/m68k-elf-gcc", "version": "13.2.0", "pin_ok": true },
      "as":      { "path": "/opt/m68k/bin/m68k-elf-as",  "version": "2.42",   "pin_ok": true },
      "ld":      { "path": "/opt/m68k/bin/m68k-elf-ld",  "version": "2.42",   "pin_ok": true },
      "objcopy": { "path": "/opt/m68k/bin/m68k-elf-objcopy", "version": "2.42", "pin_ok": true }
    },
    "c_standard": "c99",
    "freestanding": true
  },

  "compiler_flags": ["-m68000", "-ffreestanding", "-fno-common"],
  "linker_flags": ["-nostdlib", "-Wl,--gc-sections"],
  "linker_script": "targets/genesis/link.ld",
  "startup_source": "targets/genesis/ral/startup.S",

  "defines": {
    "MECHA_TARGET_ID": "\"sega.genesis\"",
    "MECHA_PROFILE_RELEASE": "1"
  },
  "include_paths": [
    "src/core/include",
    "build/genesis/generated"
  ],

  // Padroes, NAO arquivos expandidos: expansao e do emissor (§3.1).
  "sources": [
    { "pattern": "src/core/**.c",              "language": "c",   "origin": "core" },
    { "pattern": "targets/genesis/ral/*.c",     "language": "c",   "origin": "ral"  },
    { "pattern": "targets/genesis/ral/*.S",     "language": "asm", "origin": "ral"  }
  ],

  "artifacts": [
    { "id": "elf", "kind": "elf", "path": "build/genesis/game.elf" },
    { "id": "rom", "kind": "binary", "path": "build/genesis/game.bin",
      "pack": { "from": "elf", "format": "objcopy-binary",
                "pad_to": 2, "pad_byte": 255,
                "checksum": "sega-genesis", "header": "targets/genesis/header.asm" } }
  ],

  "environment": {
    "cwd": "<repo_root>",
    "allow_network": false
  }
}
```

## 3. Regras de derivacao (resolver)

**O resolver e funcao pura de (`.ads`, `.gds`, perfil, `plan_version`)**: nao abre arquivo,
nao consulta `PATH`, nao faz glob. Isso e o que torna o plano testavel por snapshot e o
`caps_hash` reproduzivel. Descoberta de binario e expansao de glob acontecem no **emissor**,
que e a unica camada que pode ver o sistema de arquivos.

### 3.1 Por que `sources` sao padroes, nao arquivos

Se o resolver expandisse glob, o plano passaria a depender do conteudo do disco no instante
da resolucao. Dois builds em maquinas diferentes com o mesmo `.ads` gerariam `caps_hash`
diferente, e a verificacao de determinismo da CI viraria ruido. O emissor expande, ordena e
deduplica — e essa e a unica etapa que precisa de filesystem.

### 3.2 Resolucao de capability

`ral.requires_capabilities` e avaliado contra o `.gds`/`.ads` **antes** de emitir qualquer
coisa:

| Origem da capability | Campo consultado |
|---|---|
| `video.planes`, `video.sprites_per_*`, `video.palette_entries` | `.gds`: `planes[]`, `sprites.*`, `color.palette.entries` |
| `video.<efeito>` (booleano) | `.gds`: `effects[]` |
| `storage.sram` | `.ads`: regiao `save_ram` |
| demais (audio, runtime, input) | `.ads`: `ral.provides_capabilities` |

Expressoes suportadas: `id`, `id >= N`, `id <= N`. Capability fora do vocabulario
(`src/build/capabilities.zig`) e erro, nao aviso. Capability exigida e nao satisfeita e erro
com o campo do `.gds` na mensagem (ADR 0006).

### 3.3 Invariantes verificadas antes de emitir

1. Toda `requires_capabilities` da RAL e satisfeita (§3.2).
2. Nenhum caminho (`artifacts[].path`, `linker_script`, `startup_source`) sai da raiz do
   repositorio (`..`) — SECURITY.md §4.
3. Nenhuma flag de compilacao ou linkagem contem metacaractere de shell (`; | ` $ & > <`).
4. `toolchain_version_pin` presente quando `profile != debug` e `status` e `playable`+
   (reprodutibilidade).

Qualquer violacao ⇒ diagnostico com caminho do campo e **nada e emitido**.


O plano é **função pura** de `.ads`, `.gds`, perfil e do ambiente de toolchain.

| Campo do plano | Derivado de |
|---|---|
| `toolchain.programs[*].path` | resolução no `PATH` + `toolchain.toolchain_version_pin` |
| `compiler_flags` | `toolchain.flags.compile` + perfil (`-O0`/`-O2`/`-Os`) + alvo |
| `linker_flags` | `toolchain.flags.link` + perfil |
| `defines` | `ME​cha_caps.h` já cobre capabilities; `defines` só para identificadores |
| `sources` | `ral.sources` do `.ads` + `src/core/**.c` (fixo); ver §3.1 |
| `artifacts` | `artifacts[]` do `.ads`, com `{game}` substituído |
| `caps_hash` | sha256 do `.ads` + `.gds` + `plan_version` |

**Proibições no resolver:** nada de glob implícito fora de `src/core`; nada de "compilar o
que encontrar"; nada de rede; nada de `sh -c`.

## 4. Invariantes verificadas antes de emitir

1. Toda `requires_capabilities` de `ral.requires_capabilities` é satisfeita pelo `.gds`.
2. `caps_hash` estável entre execuções idênticas (teste de determinismo).
3. `toolchain.programs.*.pin_ok == true` para alvos `playable`+ em `release`.
4. `linker_script` e `startup_source` existem e estão dentro da raiz do repositório
   (SECURITY.md §4).
5. Nenhum flag contém `;`, `|`, `` ` `` ou `$(` (sem injeção de shell).

Falha em qualquer invariante ⇒ erro com caminho do campo no `.ads`, e nada é emitido.

## 5. Emissores

| Backend | Quando | Saída |
|---|---|---|
| `direct` | padrão até ~60 arquivos | Zig `std.Build.Step.Run` por objeto + link |
| `ninja` | > 60 arquivos ou `--backend ninja` | `build/<target>/build.ninja` |
| `print` | debug e CI de snapshot | JSON do plano em stdout |

Um emissor **não** pode alterar o plano. Se precisa de informação que não está lá, o plano
está incompleto — corrigir o plano, não o emissor.

## 6. Testes obrigatórios

```sh
# snapshot do plano
zig build plan -Dtarget-id=sega.genesis -Dprofile=release

# determinismo (duas execucoes, mesmo hash)
zig build plan -Dtarget-id=sega.genesis | sha256sum

# recusa: capability exigida nao satisfeita (exit 1, mensagem com o campo do .gds)
```

Testes automatizados em `src/build/resolver.zig`:

- plano com flags do perfil (default do `.ads` + perfil, nunca removendo);
- capability de contagem abaixo do exigido ⇒ erro (`video.planes >= 4` em alvo com 2);
- capability de efeito ausente ⇒ erro (`video.alpha_blend` fora de `effects[]`);
- `release` sem pin em alvo `playable` ⇒ erro;
- `caps_hash` deterministico e sensivel ao perfil;
- serializacao ZON deterministica.


## 7. O que o plano NÃO contém

- Regras de negócio de build (nada de `if os == windows`).
- Conhecimento de hardware (está no `.ads`/`.gds`).
- Caminhos fora da raiz do repositório, exceto binários de toolchain.
- Estado mutável entre builds (cache é responsabilidade do Ninja/Zig).
