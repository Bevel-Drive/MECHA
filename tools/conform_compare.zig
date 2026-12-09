// SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0
//! MECHA — `mecha conform-compare`: compara o relatorio binario da sonda de ABI
//! com `expected.zon`.
//!
//! Norma: docs/specs/abi-probe.md §4 e §5.
//!
//! Uso: mecha-conform-compare <report.bin> <expected.zon>
//! Saida: 0 conforme · 1 divergencia · 2 relatorio ilegivel

const std = @import("std");

const magic: u32 = 0x4D454348; // "MECH"
const report_bytes: usize = 40;

/// Offsets e larguras de `struct mecha_abi_report`. Ordem identica ao header C.
const Field = struct {
    name: []const u8,
    bytes: u8,
    offset: usize,
};

const layout = [_]Field{
    .{ .name = "magic", .bytes = 4, .offset = 0 },
    .{ .name = "report_version", .bytes = 2, .offset = 4 },
    .{ .name = "probe_flags", .bytes = 2, .offset = 6 },
    .{ .name = "target_id_hash", .bytes = 4, .offset = 8 },
    .{ .name = "char_bits", .bytes = 1, .offset = 12 },
    .{ .name = "short_bytes", .bytes = 1, .offset = 13 },
    .{ .name = "int_bytes", .bytes = 1, .offset = 14 },
    .{ .name = "long_bytes", .bytes = 1, .offset = 15 },
    .{ .name = "long_long_bytes", .bytes = 1, .offset = 16 },
    .{ .name = "ptr_bytes", .bytes = 1, .offset = 17 },
    .{ .name = "size_t_bytes", .bytes = 1, .offset = 18 },
    .{ .name = "mecha_size_t_bytes", .bytes = 1, .offset = 19 },
    .{ .name = "max_align", .bytes = 1, .offset = 20 },
    .{ .name = "fn_ptr_bytes", .bytes = 1, .offset = 21 },
    .{ .name = "endian_little", .bytes = 1, .offset = 22 },
    .{ .name = "has_fpu", .bytes = 1, .offset = 23 },
    .{ .name = "sizeof_sprite_cmd", .bytes = 2, .offset = 24 },
    .{ .name = "offsetof_sprite_cmd_priority", .bytes = 2, .offset = 26 },
    .{ .name = "sizeof_probe_vec2", .bytes = 2, .offset = 28 },
    .{ .name = "offsetof_probe_vec2_y", .bytes = 2, .offset = 30 },
    .{ .name = "by_value_call_result", .bytes = 4, .offset = 32 },
    .{ .name = "checksum", .bytes = 4, .offset = 36 },
};

const Fields = struct {
    magic: ?u64 = null,
    report_version: ?u64 = null,
    probe_flags: ?u64 = null,
    target_id_hash: ?u64 = null,
    char_bits: ?u64 = null,
    short_bytes: ?u64 = null,
    int_bytes: ?u64 = null,
    long_bytes: ?u64 = null,
    long_long_bytes: ?u64 = null,
    ptr_bytes: ?u64 = null,
    size_t_bytes: ?u64 = null,
    mecha_size_t_bytes: ?u64 = null,
    max_align: ?u64 = null,
    fn_ptr_bytes: ?u64 = null,
    endian_little: ?u64 = null,
    has_fpu: ?u64 = null,
    sizeof_sprite_cmd: ?u64 = null,
    offsetof_sprite_cmd_priority: ?u64 = null,
    sizeof_probe_vec2: ?u64 = null,
    offsetof_probe_vec2_y: ?u64 = null,
    by_value_call_result: ?u64 = null,
    checksum: ?u64 = null,
};

const AnyOfEntry = struct {
    field: []const u8 = "",
    values: []const u64 = &.{},
};

const NotMeasured = struct {
    field: []const u8 = "",
    reason: []const u8 = "",
};

const MeasuredWith = struct {
    toolchain: []const u8 = "",
    version: []const u8 = "",
    flags: []const []const u8 = &.{},
    note: []const u8 = "",
};

const Expected = struct {
    target: []const u8 = "",
    report_version: u16 = 1,
    declared_by: []const u8 = "",
    measured_with: ?MeasuredWith = null,
    fields: Fields = .{},
    any_of: []const AnyOfEntry = &.{},
    not_measured: []const NotMeasured = &.{},
};

fn readAll(allocator: std.mem.Allocator, io: std.Io, path: []const u8) ![]u8 {
    return std.Io.Dir.cwd().readFileAlloc(io, path, allocator, .limited(1 << 20));
}

fn fieldAt(raw: []const u8, offset: usize, bytes: u8, little: bool) u64 {
    var value: u64 = 0;
    var index: usize = 0;
    while (index < bytes) : (index += 1) {
        const byte: u64 = raw[offset + index];
        if (little) {
            value |= byte << @intCast(index * 8);
        } else {
            value = (value << 8) | byte;
        }
    }
    return value;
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

    if (raw.len < report_bytes) {
        try out.print("erro: relatorio truncado ({d} bytes, esperado {d})\n", .{ raw.len, report_bytes });
        try out.flush();
        return 2;
    }

    // A endianness e deduzida do magic: o campo `endian_little` do relatorio e
    // justamente um dos dados medidos, entao nao pode ser usado para le-lo.
    const guess_little = fieldAt(raw, 0, 4, true);
    const guess_big = fieldAt(raw, 0, 4, false);
    const little = if (guess_little == magic)
        true
    else if (guess_big == magic)
        false
    else {
        try out.print("erro: magic nao reconhecido (LE=0x{X:0>8} BE=0x{X:0>8})\n", .{ guess_little, guess_big });
        try out.flush();
        return 2;
    };

    var arena_state: std.heap.ArenaAllocator = .init(allocator);
    defer arena_state.deinit();
    var diagnostics: std.zon.parse.Diagnostics = undefined;
    const source = try std.Io.Dir.cwd().readFileAllocOptions(
        io,
        expected_path,
        allocator,
        .limited(1 << 20),
        .of(u8),
        0,
    );
    defer allocator.free(source);
    const expected = std.zon.parse.fromSlice(Expected, .{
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
    try out.print("endian do relatorio: {s}\n", .{if (little) "little" else "big"});

    var checksum: u64 = 0;
    for (raw[0 .. report_bytes - 4]) |byte| checksum += byte;
    const checksum_ok = checksum == fieldAt(raw, 36, 4, little);
    try out.print("checksum: {s}\n\n", .{if (checksum_ok) "ok" else "INVALIDO"});

    var failures: u32 = 0;
    inline for (layout) |spec| {
        const want: ?u64 = @field(expected.fields, spec.name);
        const got = fieldAt(raw, spec.offset, spec.bytes, little);

        if (want) |expected_value| {
            if (got == expected_value) {
                try out.print("  ok {s}: {d}\n", .{ spec.name, got });
            } else {
                try out.print("  FAIL {s}: {d}, esperado {d}\n", .{ spec.name, got, expected_value });
                failures += 1;
            }
        } else {
            var matched = false;
            var listed = false;
            for (expected.any_of) |entry| {
                if (!std.mem.eql(u8, entry.field, spec.name)) continue;
                listed = true;
                for (entry.values) |candidate| {
                    if (got == candidate) matched = true;
                }
            }
            if (listed) {
                if (matched) {
                    try out.print("  ok {s}: {d} (any_of)\n", .{ spec.name, got });
                } else {
                    try out.print("  FAIL {s}: {d} fora de any_of\n", .{ spec.name, got });
                    failures += 1;
                }
            }
        }
    }

    if (!checksum_ok) {
        try out.print("\nFAIL: checksum nao confere — o transporte corrompeu o relatorio\n", .{});
        failures += 1;
    }

    if (failures > 0) {
        try out.print(
            "\n{d} divergencia(s). O .ads deste alvo esta INCORRETO ou a toolchain mudou de ABI.\n" ++
                "Ver docs/specs/abi-probe.md §7 (o que fazer).\n",
            .{failures},
        );
        try out.flush();
        return 1;
    }

    try out.print("\nconforme: o hardware/toolchain faz o que o .ads declara\n", .{});
    try out.flush();
    return 0;
}
