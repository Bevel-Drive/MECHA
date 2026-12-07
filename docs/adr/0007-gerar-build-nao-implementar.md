# ADR 0007 — Gerar build, não implementar build system

**Status:** aceito · **Substitui parcialmente:** ADR 0004 (só a parte de execução do build)

## Contexto

Precisamos transformar `.ads` + `.gds` em invocações de compilador, linker e empacotador.
A pergunta "escrever nosso próprio build system ou usar um existente?" tem uma terceira
resposta, que é a correta: **não escrever nem usar; gerar**.

Um build system precisa resolver: grafo de dependências, checagem de incrementalidade,
paralelismo, reconstrução em mudança de flags, descoberta de headers, e cache. Isso é
trabalho de anos e completamente independente do problema do MECHA (hardware heterogêneo).
Reimplementar isso é o mesmo erro do ADR 0001, com outro nome.

## Decisão

Três camadas, com fronteiras explícitas:

```
1. RESOLUÇÃO    mecha-build (Zig)   .ads/.gds → ToolchainPlan (estrutura tipada, serializável)
2. EMISSÃO      mecha-build (Zig)   ToolchainPlan → build.ninja   (backend "ninja")
                                    ToolchainPlan → invocação direta (backend "direct")
3. EXECUÇÃO     ninja  ou  Zig      roda cc/as/ld/objcopy, incremental, paralelo
```

- **Nunca** implementamos: grafo de dependências, incrementalidade, paralelismo, cache.
- **Sempre** implementamos: o `ToolchainPlan` e as regras de derivação `.ads` → flags.
- `ninja` é o backend padrão a partir do momento em que o projeto passa de ~60 arquivos.
  Antes disso, o backend `direct` do Zig é suficiente e não adiciona dependência.

### Candidatos avaliados

| Opção | Cross-compile | Complexidade | Veredito |
|---|---|---|---|
| **Zig build** | nativo (`std.Target`) | baixa para nós | ✅ front-end (ADR 0004) |
| **Ninja** (emitido) | agnóstico | formato `.ninja` pequeno e estável | ✅ backend de execução |
| CMake + toolchain file | sim, padrão de fato | `try_compile` quebra em cross sem `CMAKE_TRY_COMPILE_TARGET_TYPE`, generator expressions ilegíveis, 3 linguagens de config | ❌ dependência grande, sem ganho |
| Meson + cross file | sim, formato próximo do `.ads` | exige Python no CI, modelo de cross rígido | ⚠️ boa inspiração, não adotar |
| Make | sim, frágil | dependência de header incorreta, sem paralelismo confiável | ❌ |
| Bazel | sim | JVM, curva alta, "hermético" custa caro em toolchain de 8 bits | ❌ |
| xmake | sim, DSL em Lua | ecossistema menor | ⚠️ interessante pela DSL, monitorar |
| GN → Ninja | sim | é exatamente o nosso padrão, mas GN é outro idioma | ⚠️ precedente, não dependência |

**Precedente que valida a escolha:** Chromium (GN → Ninja), Meson (→ Ninja) e o kernel
Linux (Kconfig → Makefile) separam *descrição* de *execução*. O MECHA faz o mesmo com um
`ToolchainPlan` no lugar do GN.

## Consequências

### Positivas
- Zero código de scheduler/dependency graph. Todo o esforço vai para `.ads` → flags.
- `build.ninja` gerado é **inspecionável**: `ninja -t commands`, `ninja -t graph`. Debugar
  build de console fica trivial.
- Determinismo: o plano é função pura de (`.ads`, `.gds`, perfil, toolchain). Mesma entrada,
  mesmo `build.ninja`, byte a byte — testável com hash.
- Trocar Ninja por outro backend = reescrever um emissor, não o sistema.

### Negativas
- Duas dependências externas na cadeia (Zig + Ninja). Ninja está em todo gerenciador de
  pacotes; aceitável.
- O `build.ninja` gerado não deve ser editado nem versionado — é artefato.
- Regras muito específicas (empacotar ROM com padding e checksum) precisam de um passo
  `run` no Ninja chamando `mecha-tool`, não de regra nativa. Aceitável.

### Neutras
- `mecha build --explain` imprime o plano **e** o comando final de cada passo.

## Alternativas consideradas

| Alternativa | Motivo da rejeição |
|---|---|
| Build system próprio (DAG, cache) | anos de trabalho, zero diferencial |
| Só Zig build, sem emissão | ok até ~60 arquivos; depois perde paralelismo entre alvos |
| Só Ninja, sem resolver | ninguém escreve `.ninja` à mão para 20 alvos |

## Critério de revisão

Se o backend `direct` do Zig aguentar 20 alvos × 200 arquivos com build incremental abaixo
de 5 s, o emissor Ninja nunca é implementado — e não há problema nenhum nisso.
