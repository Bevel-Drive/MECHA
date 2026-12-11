// SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0
//! MECHA — `mecha conform-compare`: compara o relatorio binario da sonda de ABI
//! com `expected.zon`.
//!
//! Norma: docs/specs/abi-probe.md §4 e §5. A logica vive em `src/build/abi_report.zig`
//! (compartilhada com o runner de conformidade); aqui e so a CLI.
//!
//! Uso: mecha-conform-compare <report.bin> <expected.zon>
//! Saida: 0 conforme · 1 divergencia · 2 relatorio ilegivel

const std = @import("std");
const mecha = @import("mecha_build");
const abi = mecha.abi_report;
const model = mecha.model;

fn readAll(allocator: std.mem.Allocator, io: std.Io, path: []const u8) ![]u8 {
    return std.Io.Dir.cwd().readFileAlloc(io, path, allocator, .limited(1 << 20));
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
    const report_path = argument_iterator.next() orelse "";
    const expected_path = argument_iterator.next() orelse "";
    if (report_path.len == 0 or expected_path.len == 0) {
        try out.print("uso: mecha-conform-compare <report.bin> <expected.zon>\n", .{});
        try out.flush();
        return 2;
    }

    const raw = readAll(allocator, io, report_path) catch |err| {
        try out.print("erro: {s}: {s}\n", .{ report_path, @errorName(err) });
        try out.flush();
        return 2;
    };
    defer allocator.free(raw);

    const parsed = abi.parse(raw) catch |err| {
        try out.print("erro: {s}: {s}\n", .{ report_path, @errorName(err) });
        try out.flush();
        return 2;
    };

    var arena_state: std.heap.ArenaAllocator = .init(allocator);
    defer arena_state.deinit();
    const source = try std.Io.Dir.cwd().readFileAllocOptions(
        io,
        expected_path,
        arena_state.allocator(),
        .limited(1 << 20),
        .of(u8),
        0,
    );
    var diagnostics: std.zon.parse.Diagnostics = undefined;
    const expected = std.zon.parse.fromSlice(abi.Expected, .{
        .gpa = allocator,
        .arena = arena_state.allocator(),
        .source = source,
        .diagnostics = &diagnostics,
    }) catch |err| switch (err) {
        error.OutOfMemory => return error.OutOfMemory,
        error.ParseZon => {
            diagnostics.log(expected_path);
            return 2;
        },
    };

    try out.print("alvo: {s}   relatorio: {s}\n", .{ expected.target, report_path });
    try out.print("endian do relatorio: {s}\n", .{if (parsed.little) "little" else "big"});
    try out.print("checksum: {s}\n\n", .{if (parsed.checksum_ok) "ok" else "INVALIDO"});

    var report: model.Reporter = .{};
    const checked = abi.compare(parsed, expected, report_path, &report);

    for (report.items[0..report.count]) |diag| {
        try out.print("  FAIL {s}\n", .{diag.text()});
    }

    if (report.hasErrors()) {
        try out.print(
            "\n{d} divergencia(s) em {d} campos. O .ads deste alvo esta INCORRETO ou a\n" ++
                "toolchain mudou de ABI. Ver docs/specs/abi-probe.md §7.\n",
            .{ report.count, checked },
        );
        try out.flush();
        return 1;
    }

    try out.print("{d} campos conferem. O hardware/toolchain faz o que o .ads declara.\n", .{checked});
    try out.flush();
    return 0;
}
