// SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0
//! MECHA — parser e comparador do relatorio binario da sonda de ABI.
//!
//! Norma: docs/specs/abi-probe.md §3 (relatorio de 40 bytes) e §5 (`expected.zon`).
//!
//! Existe como modulo porque TRES consumidores precisam das mesmas regras:
//! `tools/conform_compare.zig`, o runner de conformidade e os testes. Duplicar a
//! tabela de layout seria a segunda fonte de verdade do formato do relatorio.
const std = @import("std");
const model = @import("model.zig");

pub const magic: u32 = 0x4D454348; // "MECH"
pub const report_bytes: usize = 40;
pub const field_count: usize = 22;

pub const Field = struct {
    name: []const u8,
    bytes: u8,
    offset: usize,
};

/// Ordem identica a `struct mecha_abi_report` em mecha_abi_probe.h.
pub const layout = [_]Field{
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

/// `expected.zon`: o que a SPEC declara, nunca o que a sonda mediu.
pub const Fields = struct {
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

pub const AnyOfEntry = struct {
    field: []const u8 = "",
    values: []const u64 = &.{},
};

pub const NotMeasured = struct {
    field: []const u8 = "",
    reason: []const u8 = "",
};

pub const MeasuredWith = struct {
    toolchain: []const u8 = "",
    version: []const u8 = "",
    flags: []const []const u8 = &.{},
    note: []const u8 = "",
};

pub const Expected = struct {
    target: []const u8 = "",
    report_version: u16 = 1,
    declared_by: []const u8 = "",
    measured_with: ?MeasuredWith = null,
    fields: Fields = .{},
    any_of: []const AnyOfEntry = &.{},
    not_measured: []const NotMeasured = &.{},
};

pub const ParseError = error{ Truncated, BadMagic };

pub const Parsed = struct {
    values: [field_count]u64,
    little: bool,
    checksum_ok: bool,

    pub fn get(self: Parsed, comptime name: []const u8) u64 {
        return self.values[fieldIndex(name)];
    }
};

pub fn fieldIndex(comptime name: []const u8) usize {
    return comptime blk: {
        for (layout, 0..) |field, index| {
            if (std.mem.eql(u8, field.name, name)) break :blk index;
        }
        @compileError("campo desconhecido no relatorio de ABI: " ++ name);
    };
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

/// A endianness e deduzida do magic: o campo `endian_little` e um dos dados medidos,
/// entao nao pode ser usado para ler o proprio relatorio.
pub fn parse(raw: []const u8) ParseError!Parsed {
    if (raw.len < report_bytes) return error.Truncated;

    const little = if (fieldAt(raw, 0, 4, true) == magic)
        true
    else if (fieldAt(raw, 0, 4, false) == magic)
        false
    else
        return error.BadMagic;

    var values: [field_count]u64 = undefined;
    for (layout, 0..) |field, index| {
        values[index] = fieldAt(raw, field.offset, field.bytes, little);
    }

    var sum: u64 = 0;
    for (raw[0 .. report_bytes - 4]) |byte| sum += byte;

    return .{
        .values = values,
        .little = little,
        .checksum_ok = sum == values[field_count - 1],
    };
}

/// Compara o medido com o declarado. Retorna quantos campos foram verificados e
/// registra divergencias no reporter (nunca lanca: o chamador decide o exit code).
pub fn compare(
    parsed: Parsed,
    expected: Expected,
    file: []const u8,
    report: *model.Reporter,
) u32 {
    var checked: u32 = 0;

    inline for (layout, 0..) |field, index| {
        const got = parsed.values[index];
        if (@field(expected.fields, field.name)) |want| {
            checked += 1;
            if (got != want) {
                report.add(file, "{s}: {d}, esperado {d}", .{ field.name, got, want });
            }
        } else {
            var listed = false;
            var matched = false;
            for (expected.any_of) |entry| {
                if (!std.mem.eql(u8, entry.field, field.name)) continue;
                listed = true;
                for (entry.values) |candidate| {
                    if (got == candidate) matched = true;
                }
            }
            if (listed) {
                checked += 1;
                if (!matched) {
                    report.add(file, "{s}: {d} fora dos valores aceitos", .{ field.name, got });
                }
            }
        }
    }

    if (!parsed.checksum_ok) {
        report.add(file, "checksum nao confere (transporte corrompeu o relatorio)", .{});
    }
    return checked;
}

// ---------------------------------------------------------------------------
// Testes
// ---------------------------------------------------------------------------

test "fieldIndex encontra todos os campos do layout" {
    inline for (layout, 0..) |field, index| {
        try std.testing.expectEqual(index, fieldIndex(field.name));
    }
}

test "relatorio truncado e rejeitado" {
    try std.testing.expectError(error.Truncated, parse(&[_]u8{ 0, 1, 2 }));
}

test "magic invalido e rejeitado" {
    var raw: [report_bytes]u8 = @splat(0);
    try std.testing.expectError(error.BadMagic, parse(&raw));
}
