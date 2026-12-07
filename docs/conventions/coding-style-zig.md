# Estilo de código — Zig (host-only)

## 1. Escopo

Zig roda **exclusivamente no host**: build system, validadores de schema, pipeline de
assets, harness de testes, ferramentas. Zig não compila para m68k, Z80, 6502, 65816 nem
SH-4 — e isso não vai mudar. Não proponha o contrário.

## 2. Versão

`minimum_zig_version` fixada em `build.zig.zon`. Atualizar é PR dedicado com changelog.

## 3. Regras

1. Sem `std.debug.print` em código de produção; use `std.log.scoped(.mecha_<módulo>)`.
2. `allocator: std.mem.Allocator` é sempre o primeiro parâmetro de função que aloca, e o
   chamador é dono da política. Nada de `GeneralPurposeAllocator` global.
3. `defer` para todo recurso; proibido `errdefer` ausente quando a aquisição precede algo
   que pode falhar.
4. Erros: `error{ TargetNotFound, SchemaViolation, ToolchainUnavailable, AssetInvalid }`
   nomeados e documentados. Proibido `anyerror` em API pública interna — use o conjunto.
5. Unidades no nome, igual ao C: `timeout_ms`, `rom_size_bytes`.
6. `comptime` para validação de schema e tabelas de capability; **não** para lógica de
   negócio (complica debug).
7. Nenhum `@panic` fora de `unreachable` comprovado. Build de ferramenta deve reportar erro
   com contexto de arquivo/linha do `.ads`.
8. Testes em `test { ... }` no mesmo arquivo do código testado (padrão Zig).

## 4. Estrutura do `build.zig`

```zig
const mecha = @import("mecha");

pub fn build(b: *std.Build) !void {
    const target_id = b.option([]const u8, "target", "ADS target id (ex.: sega.genesis)")
        orelse "host";
    const profile = b.option(mecha.Profile, "profile", "debug|release|conformance")
        orelse .debug;

    // 1. carrega e valida .ads/.gds
    const plan = try mecha.Resolver.resolve(b, .{ .target_id = target_id, .profile = profile });
    // 2. gera mecha_caps.h e asset plan
    try mecha.Generator.emit_capabilities(b, plan);
    // 3. delega compilação à toolchain externa
    try mecha.Toolchain.invoke(b, plan);
}
```

O `build.zig` **não contém** flags de compilador, endereços ou resoluções. Tudo vem do
`ToolchainPlan`.

## 5. Nomes

`Mecha<Coisa>` para tipos, `mecha_<verbo>` para funções de módulo, `SCREAMING_SNAKE` só para
constantes de compile-time. Arquivos `snake_case.zig`.

## 6. Proibições

- `@embedFile` de assets de jogo (assets vão pelo pipeline, não pelo binário da ferramenta).
- Dependência de rede no build.
- `std.process.Child` sem timeout e sem captura de stderr — um `gcc` travado trava a CI.
- Código gerado por IA sem teste de fumaça (`zig build tool -- --help` no CI).
