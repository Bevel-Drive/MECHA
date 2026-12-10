// SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0
//! MECHA — resolucao de `.ads` + `.gds` em `ToolchainPlan`.
//!
//! Norma: docs/specs/build-plan.md §3 e §4
//!
//! Regras de ferro:
//!  - funcao PURA: nao le filesystem, nao consulta PATH, nao faz glob;
//!  - determinismo: mesma entrada ⇒ mesmo `caps_hash` e mesmos bytes;
//!  - capability ausente e erro, nunca degradacao (ADR 0006);
//!  - nenhuma decisao de hardware aqui: tudo vem do `.ads`/`.gds`.
const std = @import("std");
const model = @import("model.zig");
const plan_mod = @import("plan.zig");
const capabilities = @import("capabilities.zig");

pub const Profile = plan_mod.Profile;
pub const Plan = plan_mod.Plan;

pub const ResolveError = error{OutOfMemory};

/// FNV-1a 64 sobre os bytes de entrada + versao do plano.
fn fingerprint(hasher: *std.hash.Fnv1a_64, bytes: []const u8) void {
    hasher.update(bytes);
}

fn hexHash(allocator: std.mem.Allocator, value: u64) ResolveError![]const u8 {
    var buffer: [16]u8 = undefined;
    const text = std.fmt.bufPrint(&buffer, "{x:0>16}", .{value}) catch unreachable;
    return try allocator.dupe(u8, text);
}

/// Impressao digital do par (.ads, .gds) + versao do plano.
///
/// O perfil NAO entra no hash: `mecha_caps.h` e o mesmo para debug e release, e o
/// header gerado usa exatamente este valor. Incluir o perfil faria o mesmo hardware
/// produzir dois headers diferentes — e um deles ficaria desatualizado em silencio.
pub fn capsHash(
    allocator: std.mem.Allocator,
    ads_bytes: []const u8,
    gds_bytes: []const u8,
) ResolveError![]const u8 {
    var hasher = std.hash.Fnv1a_64.init();
    fingerprint(&hasher, ads_bytes);
    fingerprint(&hasher, gds_bytes);
    fingerprint(&hasher, &[_]u8{plan_mod.plan_version});
    return hexHash(allocator, hasher.final());
}

// ---------------------------------------------------------------------------
// Derivação de binarios por familia de toolchain
// ---------------------------------------------------------------------------

const ToolNames = struct {
    cc: []const u8,
    assembler: []const u8,
    linker: []const u8,
    objcopy: []const u8,
};

fn toolNames(allocator: std.mem.Allocator, family: model.ToolchainFamily, triple: []const u8) ResolveError!ToolNames {
    return switch (family) {
        .gcc, .clang => .{
            .cc = try std.fmt.allocPrint(allocator, "{s}-gcc", .{triple}),
            .assembler = try std.fmt.allocPrint(allocator, "{s}-as", .{triple}),
            .linker = try std.fmt.allocPrint(allocator, "{s}-ld", .{triple}),
            .objcopy = try std.fmt.allocPrint(allocator, "{s}-objcopy", .{triple}),
        },
        .cc65 => .{
            .cc = try std.fmt.allocPrint(allocator, "cl65", .{}),
            .assembler = try std.fmt.allocPrint(allocator, "ca65", .{}),
            .linker = try std.fmt.allocPrint(allocator, "ld65", .{}),
            .objcopy = try std.fmt.allocPrint(allocator, "od65", .{}),
        },
        .sdcc => .{
            .cc = try std.fmt.allocPrint(allocator, "sdcc", .{}),
            .assembler = try std.fmt.allocPrint(allocator, "sdas", .{}),
            .linker = try std.fmt.allocPrint(allocator, "sdld", .{}),
            .objcopy = try std.fmt.allocPrint(allocator, "sdobjcopy", .{}),
        },
        .@"wla-dx" => .{
            .cc = try std.fmt.allocPrint(allocator, "wla-{s}", .{triple}),
            .assembler = try std.fmt.allocPrint(allocator, "wla-{s}", .{triple}),
            .linker = try std.fmt.allocPrint(allocator, "wlalink", .{}),
            .objcopy = try std.fmt.allocPrint(allocator, "wlalink", .{}),
        },
        .@"llvm-mos" => .{
            .cc = try std.fmt.allocPrint(allocator, "mos-{s}-clang", .{triple}),
            .assembler = try std.fmt.allocPrint(allocator, "mos-{s}-clang", .{triple}),
            .linker = try std.fmt.allocPrint(allocator, "mos-{s}-ld", .{triple}),
            .objcopy = try std.fmt.allocPrint(allocator, "mos-{s}-objcopy", .{triple}),
        },
        .@"tcc-816" => .{
            .cc = try std.fmt.allocPrint(allocator, "816-tcc", .{}),
            .assembler = try std.fmt.allocPrint(allocator, "816-opt", .{}),
            .linker = try std.fmt.allocPrint(allocator, "816-ld", .{}),
            .objcopy = try std.fmt.allocPrint(allocator, "816-objcopy", .{}),
        },
    };
}

fn profileFlags(profile: Profile) struct { compile: []const []const u8, link: []const []const u8 } {
    return switch (profile) {
        .debug => .{
            .compile = &.{ "-O0", "-g" },
            .link = &.{},
        },
        .release => .{
            .compile = &.{ "-O2" },
            .link = &.{"-Wl,--strip-debug"},
        },
        .conformance => .{
            .compile = &.{ "-O2" },
            .link = &.{},
        },
    };
}

// ---------------------------------------------------------------------------
// Resolucao de capability
// ---------------------------------------------------------------------------

const Requirement = struct {
    id: []const u8,
    op: enum { present, gte, lte },
    value: u64,
};

fn parseRequirement(text: []const u8) ?Requirement {
    const trimmed = std.mem.trim(u8, text, " ");
    if (std.mem.indexOf(u8, trimmed, ">=")) |index| {
        const value = std.fmt.parseInt(u64, std.mem.trim(u8, trimmed[index + 2 ..], " "), 10) catch return null;
        return .{ .id = std.mem.trim(u8, trimmed[0..index], " "), .op = .gte, .value = value };
    }
    if (std.mem.indexOf(u8, trimmed, "<=")) |index| {
        const value = std.fmt.parseInt(u64, std.mem.trim(u8, trimmed[index + 2 ..], " "), 10) catch return null;
        return .{ .id = std.mem.trim(u8, trimmed[0..index], " "), .op = .lte, .value = value };
    }
    return .{ .id = trimmed, .op = .present, .value = 0 };
}

/// Valor numerico de uma capability de contagem. `null` = nao e de contagem.
fn countValue(gds: *const model.Gds, id: []const u8) ?u64 {
    if (std.mem.eql(u8, id, "video.planes")) return gds.planes.len;
    if (std.mem.eql(u8, id, "video.sprites_per_line")) {
        if (gds.sprites) |sprites| return sprites.max_per_scanline;
        return 0;
    }
    if (std.mem.eql(u8, id, "video.sprites_per_frame")) {
        if (gds.sprites) |sprites| return sprites.max_per_frame;
        return 0;
    }
    if (std.mem.eql(u8, id, "video.palette_entries")) {
        if (gds.color.palette) |palette| return palette.entries;
        return 0;
    }
    return null;
}

/// Presenca de capability booleana: `video.*` vem de `effects`, o resto do RAL.
fn isPresent(ads: *const model.Ads, gds: *const model.Gds, id: []const u8) bool {
    if (std.mem.startsWith(u8, id, "video.")) {
        const effect_name = id["video.".len..];
        for (gds.effects) |effect| {
            if (std.mem.eql(u8, @tagName(effect), effect_name)) return true;
        }
        return false;
    }
    if (std.mem.eql(u8, id, "storage.sram")) {
        return ads.regionById("save_ram") != null;
    }
    if (ads.ral) |ral| {
        for (ral.provides_capabilities) |provided| {
            if (std.mem.eql(u8, provided, id)) return true;
        }
    }
    return false;
}

fn checkRequirement(
    ads: *const model.Ads,
    gds: *const model.Gds,
    requirement: Requirement,
    report: *model.Reporter,
    file: []const u8,
) void {
    switch (requirement.op) {
        .gte, .lte => {
            const value = countValue(gds, requirement.id) orelse {
                report.add(file, "ral.requires_capabilities: \"{s}\" nao e capability de contagem", .{requirement.id});
                return;
            };
            const satisfied = if (requirement.op == .gte)
                value >= requirement.value
            else
                value <= requirement.value;
            if (!satisfied) {
                const gds_field = gdsFieldFor(requirement.id);
                report.add(
                    file,
                    "capability \"{s}\" exige {s} {d}, alvo tem {d} ({s} no .gds)",
                    .{
                        requirement.id,
                        if (requirement.op == .gte) ">=" else "<=",
                        requirement.value,
                        value,
                        gds_field,
                    },
                );
            }
        },
        .present => {
            if (!isPresent(ads, gds, requirement.id)) {
                report.add(
                    file,
                    "capability \"{s}\" nao existe no alvo (ver effects[] / ral.provides_capabilities)",
                    .{requirement.id},
                );
            }
        },
    }
}

fn gdsFieldFor(id: []const u8) []const u8 {
    if (std.mem.eql(u8, id, "video.planes")) return "planes[]";
    if (std.mem.eql(u8, id, "video.sprites_per_line")) return "sprites.max_per_scanline";
    if (std.mem.eql(u8, id, "video.sprites_per_frame")) return "sprites.max_per_frame";
    if (std.mem.eql(u8, id, "video.palette_entries")) return "color.palette.entries";
    return "ral.provides_capabilities";
}

fn hasShellMeta(text: []const u8) bool {
    for (text) |byte| {
        switch (byte) {
            ';', '|', '`', '$', '&', '>', '<', '\n', '\r' => return true,
            else => {},
        }
    }
    return false;
}

fn pathEscapesRepository(path: []const u8) bool {
    return std.mem.indexOf(u8, path, "..") != null;
}

// ---------------------------------------------------------------------------
// Resolucao
// ---------------------------------------------------------------------------

pub const ResolveInput = struct {
    ads: *const model.Ads,
    gds: *const model.Gds,
    profile: Profile,
    ads_bytes: []const u8,
    gds_bytes: []const u8,
    /// Caminho do .ads, usado nos diagnosticos.
    ads_path: []const u8 = "mecha.ads",
};

pub fn resolve(allocator: std.mem.Allocator, input: ResolveInput, report: *model.Reporter) ResolveError!Plan {
    const ads = input.ads;
    const gds = input.gds;

    // --- invariante 1: capabilities exigidas pela RAL ---
    if (ads.ral) |ral| {
        for (ral.requires_capabilities) |text| {
            const requirement = parseRequirement(text) orelse {
                report.add(input.ads_path, "ral.requires_capabilities: expressao invalida \"{s}\"", .{text});
                continue;
            };
            if (capabilities.find(requirement.id) == null) {
                report.add(input.ads_path, "ral.requires_capabilities: \"{s}\" fora do vocabulario", .{requirement.id});
                continue;
            }
            checkRequirement(ads, gds, requirement, report, input.ads_path);
        }
    }

    // --- invariante 2: caminhos confinados ao repositorio (SECURITY.md §4) ---
    if (pathEscapesRepository(ads.toolchain.linker_script)) {
        report.add(input.ads_path, "toolchain.linker_script: \"..\" proibido", .{});
    }
    if (pathEscapesRepository(ads.toolchain.startup_source)) {
        report.add(input.ads_path, "toolchain.startup_source: \"..\" proibido", .{});
    }
    for (ads.artifacts) |artifact| {
        if (pathEscapesRepository(artifact.path)) {
            report.add(input.ads_path, "artifacts.{s}.path: \"..\" proibido", .{artifact.id});
        }
    }

    // --- invariante 3: flags sem metacaractere de shell ---
    for (ads.toolchain.flags.compile) |flag| {
        if (hasShellMeta(flag)) {
            report.add(input.ads_path, "toolchain.flags.compile: \"{s}\" tem metacaractere de shell", .{flag});
        }
    }
    for (ads.toolchain.flags.link) |flag| {
        if (hasShellMeta(flag)) {
            report.add(input.ads_path, "toolchain.flags.link: \"{s}\" tem metacaractere de shell", .{flag});
        }
    }

    // --- invariante 4: pin de toolchain em alvos jogaveis ---
    const pinned = ads.toolchain.toolchain_version_pin != null;
    const needs_pin = input.profile != .debug and
        (ads.status == .playable or ads.status == .certified);
    if (needs_pin and !pinned) {
        report.add(input.ads_path, "toolchain.toolchain_version_pin: obrigatorio para status `{s}` em `{s}`", .{
            @tagName(ads.status),
            @tagName(input.profile),
        });
    }

    // --- caps_hash: impressao digital das entradas ---
    const hash = try capsHash(allocator, input.ads_bytes, input.gds_bytes);

    // --- toolchain ---
    const names = try toolNames(allocator, ads.toolchain.family, ads.toolchain.target_triple);
    const programs = try allocator.alloc(plan_mod.ToolProgram, 4);
    programs[0] = .{ .role = "cc", .binary = names.cc, .version_pin = ads.toolchain.toolchain_version_pin, .pin_ok = pinned };
    programs[1] = .{ .role = "as", .binary = names.assembler, .version_pin = ads.toolchain.toolchain_version_pin, .pin_ok = pinned };
    programs[2] = .{ .role = "ld", .binary = names.linker, .version_pin = ads.toolchain.toolchain_version_pin, .pin_ok = pinned };
    programs[3] = .{ .role = "objcopy", .binary = names.objcopy, .version_pin = ads.toolchain.toolchain_version_pin, .pin_ok = pinned };

    // --- flags: default do .ads + perfil (nunca remove) ---
    const extra = profileFlags(input.profile);
    const compiler_flags = try joinFlags(allocator, ads.toolchain.flags.compile, extra.compile);
    const linker_flags = try joinFlags(allocator, ads.toolchain.flags.link, extra.link);

    // --- defines ---
    const defines = try allocator.alloc(plan_mod.Define, 3);
    defines[0] = .{ .name = "MECHA_TARGET_ID", .value = try std.fmt.allocPrint(allocator, "\"{s}\"", .{ads.id}) };
    defines[1] = .{ .name = "MECHA_SOURCE_ABI", .value = try std.fmt.allocPrint(allocator, "\"{s}\"", .{ads.toolchain.source_abi}) };
    defines[2] = .{
        .name = "MECHA_PROFILE",
        .value = try std.fmt.allocPrint(allocator, "\"{s}\"", .{@tagName(input.profile)}),
    };

    // --- include paths ---
    const include_paths = try allocator.alloc([]const u8, 2);
    include_paths[0] = "src/core/include";
    include_paths[1] = try std.fmt.allocPrint(allocator, "build/{s}/generated", .{familyOf(ads.id)});

    // --- fonts ---
    var source_count: usize = 1; // core
    if (ads.ral) |ral| source_count += ral.sources.len;
    const sources = try allocator.alloc(plan_mod.SourceSet, source_count);
    sources[0] = .{ .pattern = "src/core/**.c", .language = .c, .origin = .core };
    var source_index: usize = 1;
    if (ads.ral) |ral| {
        for (ral.sources) |pattern| {
            sources[source_index] = .{
                .pattern = pattern,
                .language = if (std.mem.endsWith(u8, pattern, ".S")) .assembly else .c,
                .origin = .ral,
            };
            source_index += 1;
        }
    }

    // --- artefatos ---
    const artifacts = try allocator.alloc(plan_mod.ArtifactPlan, ads.artifacts.len);
    for (ads.artifacts, 0..) |artifact, index| {
        artifacts[index] = .{
            .id = artifact.id,
            .kind = @tagName(artifact.kind),
            .path = artifact.path,
            .endianness = if (artifact.endianness) |endianness| @tagName(endianness) else null,
            .pad_to_alignment = artifact.pad_to_alignment,
            .pad_byte = artifact.pad_byte,
        };
    }

    return .{
        .target = ads.id,
        .profile = input.profile,
        .status = @tagName(ads.status),
        .source_abi = ads.toolchain.source_abi,
        .binary_abi = ads.toolchain.abi,
        .c_standard = ads.toolchain.c_standard,
        .freestanding = ads.toolchain.freestanding,
        .caps_hash = hash,
        .toolchain_family = @tagName(ads.toolchain.family),
        .target_triple = ads.toolchain.target_triple,
        .programs = programs,
        .compiler_flags = compiler_flags,
        .linker_flags = linker_flags,
        .linker_script = ads.toolchain.linker_script,
        .startup_source = ads.toolchain.startup_source,
        .defines = defines,
        .include_paths = include_paths,
        .sources = sources,
        .artifacts = artifacts,
    };
}

/// `nintendo.gba` → `gba`: o diretorio de build segue o alvo, nao o vendor.
pub fn familyOf(target_id: []const u8) []const u8 {
    const first_dot = std.mem.indexOfScalar(u8, target_id, '.') orelse return target_id;
    const rest = target_id[first_dot + 1 ..];
    const second_dot = std.mem.indexOfScalar(u8, rest, '.') orelse return rest;
    return rest[0..second_dot];
}

fn joinFlags(
    allocator: std.mem.Allocator,
    base: []const []const u8,
    extra: []const []const u8,
) ResolveError![]const []const u8 {
    const out = try allocator.alloc([]const u8, base.len + extra.len);
    @memcpy(out[0..base.len], base);
    @memcpy(out[base.len..], extra);
    return out;
}

// ---------------------------------------------------------------------------
// Testes
// ---------------------------------------------------------------------------

const testing = std.testing;

fn testTarget() struct { ads: model.Ads, gds: model.Gds } {
    return .{
        .ads = .{
            .schema = "mecha.ads/1",
            .id = "test.sys",
            .status = .playable,
            .toolchain = .{
                .family = .gcc,
                .target_triple = "test-elf",
                .abi = "mecha.test.bare",
                .source_abi = "mecha.abi/1",
                .linker = "ld",
                .linker_script = "targets/test/link.ld",
                .startup_source = "targets/test/startup.S",
                .toolchain_version_pin = "1.0.0",
                .flags = .{ .compile = &.{"-mtest"}, .link = &.{"-nostdlib"} },
            },
            .artifacts = &.{.{ .id = "rom", .kind = .binary, .path = "build/test/{game}.bin", .pad_to_alignment = 2 }},
            .ral = .{
                .module = "mecha_ral_test",
                .sources = &.{"targets/test/ral/*.c"},
                .requires_capabilities = &.{ "video.planes >= 2", "audio.psg" },
                .provides_capabilities = &.{"audio.psg"},
            },
        },
        .gds = .{
            .schema = "mecha.gds/1",
            .id = "test.sys.vdp",
            .target = "test.sys",
            .planes = &.{
                .{ .id = "a", .entry_bits = 8, .entry_layout = &.{.{ .field = "tile", .bits = 8 }} },
                .{ .id = "b", .entry_bits = 8, .entry_layout = &.{.{ .field = "tile", .bits = 8 }} },
            },
            .absent = &.{"alpha_blend"},
        },
    };
}

test "resolve produz plano com flags do perfil" {
    var arena_state: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena_state.deinit();
    const allocator = arena_state.allocator();

    const target = testTarget();
    var report: model.Reporter = .{};

    const plan = try resolve(allocator, .{
        .ads = &target.ads,
        .gds = &target.gds,
        .profile = .release,
        .ads_bytes = "ads",
        .gds_bytes = "gds",
    }, &report);

    try testing.expectEqual(@as(usize, 0), report.count);
    try testing.expectEqualStrings("test.sys", plan.target);
    try testing.expectEqualStrings("-mtest", plan.compiler_flags[0]);
    try testing.expectEqualStrings("-O2", plan.compiler_flags[1]);
    try testing.expectEqualStrings("test-elf-gcc", plan.programs[0].binary);
    try testing.expect(plan.programs[0].pin_ok);
}

test "capability abaixo do exigido falha" {
    var arena_state: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena_state.deinit();
    const allocator = arena_state.allocator();

    var target = testTarget();
    target.ads.ral.?.requires_capabilities = &.{"video.planes >= 4"};
    var report: model.Reporter = .{};

    _ = try resolve(allocator, .{
        .ads = &target.ads,
        .gds = &target.gds,
        .profile = .debug,
        .ads_bytes = "a",
        .gds_bytes = "g",
    }, &report);

    try testing.expect(report.hasErrors());
    var found = false;
    for (report.items[0..report.count]) |diag| {
        if (std.mem.indexOf(u8, diag.text(), "video.planes") != null) found = true;
    }
    try testing.expect(found);
}

test "capability de efeito ausente falha" {
    var arena_state: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena_state.deinit();
    const allocator = arena_state.allocator();

    var target = testTarget();
    target.ads.ral.?.requires_capabilities = &.{"video.alpha_blend"};
    var report: model.Reporter = .{};

    _ = try resolve(allocator, .{
        .ads = &target.ads,
        .gds = &target.gds,
        .profile = .debug,
        .ads_bytes = "a",
        .gds_bytes = "g",
    }, &report);

    try testing.expect(report.hasErrors());
}

test "release sem pin de toolchain falha em alvo playable" {
    var arena_state: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena_state.deinit();
    const allocator = arena_state.allocator();

    var target = testTarget();
    target.ads.toolchain.toolchain_version_pin = null;
    var report: model.Reporter = .{};

    _ = try resolve(allocator, .{
        .ads = &target.ads,
        .gds = &target.gds,
        .profile = .release,
        .ads_bytes = "a",
        .gds_bytes = "g",
    }, &report);

    var found = false;
    for (report.items[0..report.count]) |diag| {
        if (std.mem.indexOf(u8, diag.text(), "toolchain_version_pin") != null) found = true;
    }
    try testing.expect(found);
}

test "caps_hash e deterministico e independente do perfil" {
    var arena_state: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena_state.deinit();
    const allocator = arena_state.allocator();

    const target = testTarget();
    var first_report: model.Reporter = .{};
    var second_report: model.Reporter = .{};

    const first = try resolve(allocator, .{
        .ads = &target.ads,
        .gds = &target.gds,
        .profile = .release,
        .ads_bytes = "ads",
        .gds_bytes = "gds",
    }, &first_report);

    const second = try resolve(allocator, .{
        .ads = &target.ads,
        .gds = &target.gds,
        .profile = .release,
        .ads_bytes = "ads",
        .gds_bytes = "gds",
    }, &second_report);

    try testing.expectEqualStrings(first.caps_hash, second.caps_hash);

    const debug_plan = try resolve(allocator, .{
        .ads = &target.ads,
        .gds = &target.gds,
        .profile = .debug,
        .ads_bytes = "ads",
        .gds_bytes = "gds",
    }, &first_report);

    // O perfil muda flags, nao hardware: o hash tem que ser o mesmo, senao
    // `mecha_caps.h` divergiria entre debug e release para o mesmo alvo.
    try testing.expectEqualStrings(first.caps_hash, debug_plan.caps_hash);
    // ...mas o plano continua sensivel ao perfil, nas flags.
    try testing.expect(!std.mem.eql(u8, first.compiler_flags[1], debug_plan.compiler_flags[1]));
}

test "serializacao ZON do plano e deterministica" {
    var arena_state: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena_state.deinit();
    const allocator = arena_state.allocator();

    const target = testTarget();
    var report: model.Reporter = .{};
    const plan = try resolve(allocator, .{
        .ads = &target.ads,
        .gds = &target.gds,
        .profile = .conformance,
        .ads_bytes = "ads",
        .gds_bytes = "gds",
    }, &report);

    var first: std.Io.Writer.Allocating = .init(allocator);
    defer first.deinit();
    try plan_mod.writeZon(&first.writer, &plan);

    var second: std.Io.Writer.Allocating = .init(allocator);
    defer second.deinit();
    try plan_mod.writeZon(&second.writer, &plan);

    try testing.expectEqualStrings(first.written(), second.written());
    try testing.expect(std.mem.indexOf(u8, first.written(), ".plan_version = 1") != null);
}
