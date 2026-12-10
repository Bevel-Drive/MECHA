// SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0
//! MECHA — `mecha caps`: gera `mecha_caps.h` a partir do `.ads`/`.gds`.
//!
//! Uso:
//!   mecha-caps [target-id]        (sem argumento: todos os alvos de `targets/`)
//!
//! Saida: build/<family>/generated/mecha_caps.h
//! Exit:  0 ok · 1 dado faltando/invalido · 2 alvo nao encontrado / parse falhou
//!
//! Norma: docs/specs/abi-spec.md, prompts/codex/S1-caps-generator.md
const std = @import("std");
const mecha = @import("mecha_build");
const model = mecha.model;
const resolver = mecha.resolver;
const emit_caps = mecha.caps;

const max_file_bytes = 1 << 20;

const Loaded = struct {
    ads: model.Ads,
    gds: model.Gds,
    ads_bytes: []const u8,
    gds_bytes: []const u8,
    ads_path: []const u8,
    gds_path: []const u8,
};

fn readFile(allocator: std.mem.Allocator, io: std.Io, path: []const u8) ![]u8 {
    return std.Io.Dir.cwd().readFileAlloc(io, path, allocator, .limited(max_file_bytes));
}

fn parseZon(
    comptime T: type,
    allocator: std.mem.Allocator,
    arena: std.mem.Allocator,
    io: std.Io,
    path: []const u8,
) !T {
    const bytes = try readFile(allocator, io, path);
    defer allocator.free(bytes);
    const source = try arena.allocSentinel(u8, bytes.len, 0);
    @memcpy(source, bytes);

    var diagnostics: std.zon.parse.Diagnostics = undefined;
    return std.zon.parse.fromSlice(T, .{
        .gpa = allocator,
        .arena = arena,
        .source = source,
        .diagnostics = &diagnostics,
    }) catch |err| switch (err) {
        error.OutOfMemory => return error.OutOfMemory,
        error.ParseZon => {
            diagnostics.log(path);
            return error.ParseZon;
        },
    };
}

fn loadTarget(
    allocator: std.mem.Allocator,
    arena: std.mem.Allocator,
    io: std.Io,
    family: []const u8,
) !Loaded {
    const ads_path = try std.fmt.allocPrint(arena, "targets/{s}/mecha.ads", .{family});
    const gds_path = try std.fmt.allocPrint(arena, "targets/{s}/mecha.gds", .{family});
    // Arena: o buffer vive enquanto o alvo esta sendo gerado, e morre junto com ele.
    const ads_bytes = try readFile(arena, io, ads_path);
    const gds_bytes = try readFile(arena, io, gds_path);

    const ads = try parseZon(model.Ads, allocator, arena, io, ads_path);
    const gds = try parseZon(model.Gds, allocator, arena, io, gds_path);

    return .{
        .ads = ads,
        .gds = gds,
        .ads_bytes = ads_bytes,
        .gds_bytes = gds_bytes,
        .ads_path = ads_path,
        .gds_path = gds_path,
    };
}

fn generateOne(
    allocator: std.mem.Allocator,
    io: std.Io,
    out: *std.Io.Writer,
    err: *std.Io.Writer,
    family: []const u8,
) !bool {
    var arena_state: std.heap.ArenaAllocator = .init(allocator);
    defer arena_state.deinit();
    const arena = arena_state.allocator();

    const target = loadTarget(allocator, arena, io, family) catch |load_error| {
        try err.print("erro: {s}: {s}\n", .{ family, @errorName(load_error) });
        return false;
    };

    var report: model.Reporter = .{};
    model.validateAds(&target.ads, target.ads_path, &report);
    model.validateGds(&target.gds, target.gds_path, &report);
    if (!std.mem.eql(u8, target.ads.id, target.gds.target)) {
        report.add(target.gds_path, "target: \"{s}\" nao casa com o id do .ads \"{s}\"",
            .{ target.gds.target, target.ads.id });
    }
    if (report.hasErrors()) {
        for (report.items[0..report.count]) |diag| {
            try err.print("ERRO {s}: {s}\n", .{ diag.file(), diag.text() });
        }
        return false;
    }

    const caps_hash = try resolver.capsHash(arena, target.ads_bytes, target.gds_bytes);

    // Gera em memoria primeiro: header parcial no disco e pior que header nenhum.
    var buffer: std.Io.Writer.Allocating = .init(allocator);
    defer buffer.deinit();

    var generate_report: model.Reporter = .{};
    try emit_caps.generate(&target.ads, &target.gds, .{
        .ads_path = target.ads_path,
        .gds_path = target.gds_path,
        .caps_hash = caps_hash,
    }, &buffer.writer, &generate_report);

    if (generate_report.hasErrors()) {
        for (generate_report.items[0..generate_report.count]) |diag| {
            try err.print("ERRO {s}: {s}\n", .{ diag.file(), diag.text() });
        }
        return false;
    }

    const family_dir = resolver.familyOf(target.ads.id);
    const directory = try std.fmt.allocPrint(arena, "build/{s}/generated", .{family_dir});
    try std.Io.Dir.cwd().createDirPath(io, directory);
    const path = try std.fmt.allocPrint(arena, "{s}/mecha_caps.h", .{directory});

    const file = try std.Io.Dir.cwd().createFile(io, path, .{});
    defer file.close(io);
    var file_buffer: [16384]u8 = undefined;
    var writer = file.writer(io, &file_buffer);
    try writer.interface.writeAll(buffer.written());
    try writer.interface.flush();

    try out.print("gerado {s}  ({s}, caps_hash {s})\n", .{ path, target.ads.id, caps_hash });
    return true;
}

pub fn main(init: std.process.Init) !u8 {
    const allocator = init.gpa;

    var threaded: std.Io.Threaded = .init(allocator, .{});
    defer threaded.deinit();
    const io = threaded.io();

    var out_buffer: [8192]u8 = undefined;
    var out_file = std.Io.File.stdout().writer(io, &out_buffer);
    const out = &out_file.interface;

    var err_buffer: [4096]u8 = undefined;
    var err_file = std.Io.File.stderr().writer(io, &err_buffer);
    const err = &err_file.interface;

    var argument_iterator = std.process.Args.Iterator.init(init.minimal.args);
    defer argument_iterator.deinit();
    _ = argument_iterator.next(); // argv[0]

    var arena_state: std.heap.ArenaAllocator = .init(allocator);
    defer arena_state.deinit();
    const arena = arena_state.allocator();

    var failed: u32 = 0;
    if (argument_iterator.next()) |target_id| {
        if (!try generateOne(allocator, io, out, err, resolver.familyOf(target_id))) failed += 1;
    } else {
        var targets_dir = std.Io.Dir.cwd().openDir(io, "targets", .{ .iterate = true }) catch {
            try err.print("erro: diretorio `targets` nao encontrado\n", .{});
            try err.flush();
            return 2;
        };
        defer targets_dir.close(io);

        var entries = targets_dir.iterate();
        while (try entries.next(io)) |entry| {
            if (entry.kind != .directory) continue;
            const name = try arena.dupe(u8, entry.name);
            if (!try generateOne(allocator, io, out, err, name)) failed += 1;
        }
    }

    if (failed > 0) {
        try err.print("\n{d} alvo(s) sem header gerado\n", .{failed});
        try err.flush();
        return 1;
    }
    try out.flush();
    return 0;
}
