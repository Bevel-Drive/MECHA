// SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0
//! MECHA — `mecha validate`: valida todos os `.ads` e `.gds` do repositorio.
//!
//! O schema E o tipo Zig (src/build/model.zig, ADR 0008). Sem dependencia externa.
//!
//! Uso: mecha-validate [diretorio]   (default: "targets")
//! Saida: uma linha por alvo; codigo de saida 1 se houver erro.

const std = @import("std");
// Via modulo `mecha_build` (src/build/mecha_build.zig).
const mecha = @import("mecha_build");
const model = mecha.model;

const max_file_bytes = 1 << 20;

fn readZonFile(
    allocator: std.mem.Allocator,
    io: std.Io,
    path: []const u8,
) ![:0]u8 {
    return try std.Io.Dir.cwd().readFileAllocOptions(
        io,
        path,
        allocator,
        .limited(max_file_bytes),
        .of(u8),
        0,
    );
}

fn parseFile(
    comptime T: type,
    allocator: std.mem.Allocator,
    arena: std.mem.Allocator,
    io: std.Io,
    path: []const u8,
) !T {
    const source = try readZonFile(allocator, io, path);
    defer allocator.free(source);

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

pub fn main(init: std.process.Init) !u8 {
    const allocator = init.gpa;

    var threaded: std.Io.Threaded = .init(allocator, .{});
    defer threaded.deinit();
    const io = threaded.io();

    var out_buffer: [8192]u8 = undefined;
    var out_file = std.Io.File.stdout().writer(io, &out_buffer);
    const out = &out_file.interface;

    var argument_iterator = std.process.Args.Iterator.init(init.minimal.args);
    defer argument_iterator.deinit();
    _ = argument_iterator.next(); // argv[0]
    const root = argument_iterator.next() orelse "targets";

    var report: model.Reporter = .{};
    var validated: u32 = 0;
    var failed: u32 = 0;

    var root_dir = std.Io.Dir.cwd().openDir(io, root, .{ .iterate = true }) catch {
        try out.print("erro: nao foi possivel abrir \"{s}\"\n", .{root});
        try out.flush();
        return 2;
    };
    defer root_dir.close(io);

    var entries = root_dir.iterate();
    while (try entries.next(io)) |entry| {
        if (entry.kind != .directory) continue;

        var target_dir = root_dir.openDir(io, entry.name, .{}) catch continue;
        defer target_dir.close(io);

        const ads_path = try std.fmt.bufPrint(
            &target_dir_buffer,
            "{s}/{s}/mecha.ads",
            .{ root, entry.name },
        );
        const gds_path = try std.fmt.bufPrint(
            &target_dir_buffer2,
            "{s}/{s}/mecha.gds",
            .{ root, entry.name },
        );

        var arena_state: std.heap.ArenaAllocator = .init(allocator);
        defer arena_state.deinit();

        const ads = parseFile(model.Ads, allocator, arena_state.allocator(), io, ads_path) catch |err| {
            try out.print("[FAIL] {s}: {s}\n", .{ ads_path, @errorName(err) });
            failed += 1;
            continue;
        };
        const gds = parseFile(model.Gds, allocator, arena_state.allocator(), io, gds_path) catch |err| {
            try out.print("[FAIL] {s}: {s}\n", .{ gds_path, @errorName(err) });
            failed += 1;
            continue;
        };

        model.validateAds(&ads, ads_path, &report);
        model.validateGds(&gds, gds_path, &report);

        if (!std.mem.eql(u8, ads.id, gds.target)) {
            report.add(gds_path, "target: \"{s}\" nao casa com o id do .ads \"{s}\"",
                .{ gds.target, ads.id });
        }
        validated += 1;
    }

    for (report.items[0..report.count]) |diag| {
        try out.print("[FAIL] {s}: {s}\n", .{ diag.file(), diag.text() });
    }

    try out.print("\n{d} alvo(s) lido(s), {d} arquivo(s) com erro de parse, {d} diagnostico(s)\n", .{
        validated,
        failed,
        report.count,
    });
    try out.flush();

    return if (report.hasErrors() or failed > 0) 1 else 0;
}

var target_dir_buffer: [256]u8 = undefined;
var target_dir_buffer2: [256]u8 = undefined;
