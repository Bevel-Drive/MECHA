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

  "objects": [
    { "source": "targets/genesis/ral/startup.S", "language": "asm" },
    { "source": "src/core/mecha_scene.c",        "language": "c"   }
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

## 3. Regras de derivação (resolver)

O plano é **função pura** de `.ads`, `.gds`, perfil e do ambiente de toolchain.

| Campo do plano | Derivado de |
|---|---|
| `toolchain.programs[*].path` | resolução no `PATH` + `toolchain.toolchain_version_pin` |
| `compiler_flags` | `toolchain.flags.compile` + perfil (`-O0`/`-O2`/`-Os`) + alvo |
| `linker_flags` | `toolchain.flags.link` + perfil |
| `defines` | `ME​cha_caps.h` já cobre capabilities; `defines` só para identificadores |
| `objects` | descoberta de `src/core/**.c` + `ral.sources` + `games/<game>/*.c` |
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
mecha build --target host --backend print > plan_host.json      # snapshot
mecha build --target genesis --backend ninja --explain           # legível
# determinismo:
mecha build --target genesis --backend print | sha256sum   # 2x, mesmo hash
# recusa:
mecha build --target genesis --profile release --game uses_alpha # deve falhar (capability)
```

## 7. O que o plano NÃO contém

- Regras de negócio de build (nada de `if os == windows`).
- Conhecimento de hardware (está no `.ads`/`.gds`).
- Caminhos fora da raiz do repositório, exceto binários de toolchain.
- Estado mutável entre builds (cache é responsabilidade do Ninja/Zig).
