// SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0
//! MECHA — `mecha plan`: resolve um alvo em `ToolchainPlan` e imprime.
//!
//! Uso:
//!   mecha-plan <target-id> [--profile debug|release|conformance]
//!
//! Saida: plano em ZON no stdout, diagnosticos no stderr.
//! Exit: 0 ok · 1 invariante violada · 2 alvo nao encontrado / parse falhou.
//!
//! Norma: docs/specs/build-plan.md
const std = @import("std");
const mecha = @import("mecha_build");
const model = mecha.model;
const resolver = mecha.resolver;
const plan_mod = mecha.plan;

fn reportDiagnostics(
    writer: *std.Io.Writer,
    report: *const model.Reporter,
) !void {
    for (report.items[0..report.count]) |diag| {
        try writer.print("ERRO {s}: {s}\n", .{ diag.file(), diag.text() });
    }
}

pub fn main(init: std.process.Init) !u8 {
    const allocator = init.gpa;

    var threaded: std.Io.Threaded = .init(allocator, .{});
    defer threaded.deinit();
    const io = threaded.io();

    var out_buffer: [16384]u8 = undefined;
    var out_file = std.Io.File.stdout().writer(io, &out_buffer);
    const out = &out_file.interface;

    var err_buffer: [4096]u8 = undefined;
    var err_file = std.Io.File.stderr().writer(io, &err_buffer);
    const err = &err_file.interface;

    var argument_iterator = std.process.Args.Iterator.init(init.minimal.args);
    defer argument_iterator.deinit();
    _ = argument_iterator.next(); // argv[0]

    var target_id: ?[]const u8 = null;
    var profile: resolver.Profile = .debug;
    while (argument_iterator.next()) |argument| {
        if (std.mem.eql(u8, argument, "--profile")) {
            const value = argument_iterator.next() orelse {
                try err.print("erro: --profile exige um valor\n", .{});
                try err.flush();
                return 2;
            };
            profile = std.meta.stringToEnum(resolver.Profile, value) orelse {
                try err.print("erro: perfil invalido \"{s}\" (debug|release|conformance)\n", .{value});
                try err.flush();
                return 2;
            };
        } else if (std.mem.startsWith(u8, argument, "--")) {
            try err.print("erro: argumento desconhecido \"{s}\"\n", .{argument});
            try err.flush();
            return 2;
        } else {
            target_id = argument;
        }
    }

    const id = target_id orelse {
        try err.print("uso: mecha-plan <target-id> [--profile debug|release|conformance]\n", .{});
        try err.flush();
        return 2;
    };

    var arena_state: std.heap.ArenaAllocator = .init(allocator);
    defer arena_state.deinit();
    const arena = arena_state.allocator();

    const ads_path = try std.fmt.allocPrint(arena, "targets/{s}/mecha.ads", .{dirNameOf(id)});
    const gds_path = try std.fmt.allocPrint(arena, "targets/{s}/mecha.gds", .{dirNameOf(id)});

    const ads_bytes = std.Io.Dir.cwd().readFileAlloc(io, ads_path, arena, .limited(1 << 20)) catch |read_error| {
        try err.print("erro: {s}: {s}\n", .{ ads_path, @errorName(read_error) });
        try err.flush();
        return 2;
    };
    const gds_bytes = std.Io.Dir.cwd().readFileAlloc(io, gds_path, arena, .limited(1 << 20)) catch |read_error| {
        try err.print("erro: {s}: {s}\n", .{ gds_path, @errorName(read_error) });
        try err.flush();
        return 2;
    };

    var ads_diagnostics: std.zon.parse.Diagnostics = undefined;
    const ads_source = try arena.allocSentinel(u8, ads_bytes.len, 0);
    @memcpy(ads_source, ads_bytes);
    const ads = std.zon.parse.fromSlice(model.Ads, .{
        .gpa = allocator,
        .arena = arena,
        .source = ads_source,
        .diagnostics = &ads_diagnostics,
    }) catch {
        ads_diagnostics.log(ads_path);
        return 2;
    };

    var gds_diagnostics: std.zon.parse.Diagnostics = undefined;
    const gds_source = try arena.allocSentinel(u8, gds_bytes.len, 0);
    @memcpy(gds_source, gds_bytes);
    const gds = std.zon.parse.fromSlice(model.Gds, .{
        .gpa = allocator,
        .arena = arena,
        .source = gds_source,
        .diagnostics = &gds_diagnostics,
    }) catch {
        gds_diagnostics.log(gds_path);
        return 2;
    };

    // --- validacao estrutural + semantica antes de resolver ---
    var report: model.Reporter = .{};
    model.validateAds(&ads, ads_path, &report);
    model.validateGds(&gds, gds_path, &report);
    if (!std.mem.eql(u8, ads.id, gds.target)) {
        report.add(gds_path, "target: \"{s}\" nao casa com o id do .ads \"{s}\"", .{ gds.target, ads.id });
    }
    if (report.hasErrors()) {
        try reportDiagnostics(err, &report);
        try err.flush();
        return 1;
    }

    const plan = try resolver.resolve(arena, .{
        .ads = &ads,
        .gds = &gds,
        .profile = profile,
        .ads_bytes = ads_bytes,
        .gds_bytes = gds_bytes,
        .ads_path = ads_path,
    }, &report);

    if (report.hasErrors()) {
        try reportDiagnostics(err, &report);
        try err.flush();
        return 1;
    }

    try plan_mod.writeZon(out, &plan);
    try out.flush();
    return 0;
}

/// Diretorio em `targets/` e o componente `family` do id:
/// `nintendo.gba` → `gba`, `sega.genesis` → `genesis`, `nintendo.gba.ags` → `gba`.
fn dirNameOf(target_id: []const u8) []const u8 {
    const first_dot = std.mem.indexOfScalar(u8, target_id, '.') orelse return target_id;
    const rest = target_id[first_dot + 1 ..];
    const second_dot = std.mem.indexOfScalar(u8, rest, '.') orelse return rest;
    return rest[0..second_dot];
}
