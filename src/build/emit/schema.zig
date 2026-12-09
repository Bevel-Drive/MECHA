// SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0
//! MECHA — emissor de JSON Schema a partir dos tipos Zig.
//!
//! Norma: docs/adr/0008-formatos-e-stack-fechada.md
//!
//! A fonte de verdade do schema e `src/build/model.zig`. Este emissor existe por UM
//! motivo: autocomplete de editor. A saida e ARTEFATO — vive em `build/schema/`, nao e
//! versionada e nunca e editada a mao.
//!
//! Regra: se o JSON Schema gerado divergir do modelo, o bug e no emissor. Nenhum
//! contribuidor pode alterar o `.json` para "corrigir" o autocomplete.
const std = @import("std");
const model = @import("../model.zig");

pub const max_depth = 10;

pub const Error = error{
    UnsupportedType,
    TooDeep,
    OutOfMemory,
    WriteFailed,
};

/// Emite o JSON Schema de `T` como documento completo.
pub fn emit(
    writer: *std.Io.Writer,
    comptime T: type,
    comptime schema_id: []const u8,
    comptime title: []const u8,
) Error!void {
    try writer.print(
        \\{{
        \\  "$schema": "https://json-schema.org/draft/2020-12/schema",
        \\  "$id": "{s}",
        \\  "title": "{s}",
        \\  "description": "GERADO por `zig build schema` a partir de src/build/model.zig. NAO EDITAR.",
        \\  "x-generated-by": "src/build/emit/schema.zig",
        \\
    , .{ schema_id, title });

    switch (@typeInfo(T)) {
        .@"struct" => |info| try writeStructBody(writer, T, info, 1),
        else => return error.UnsupportedType,
    }

    try writer.writeAll("\n}\n");
}

fn indent(writer: *std.Io.Writer, depth: usize) Error!void {
    var index: usize = 0;
    while (index < depth) : (index += 1) try writer.writeAll("  ");
}

fn writeType(writer: *std.Io.Writer, comptime T: type, depth: usize) Error!void {
    if (depth > max_depth) return error.TooDeep;

    switch (@typeInfo(T)) {
        .optional => |info| {
            try writer.writeAll("{\"anyOf\": [");
            try writeType(writer, info.child, depth + 1);
            try writer.writeAll(", {\"type\": \"null\"}]}");
        },
        .bool => try writer.writeAll("{\"type\": \"boolean\"}"),
        .int, .comptime_int => try writer.writeAll("{\"type\": \"integer\"}"),
        .float => try writer.writeAll("{\"type\": \"number\"}"),
        .@"enum" => |info| {
            try writer.writeAll("{\"type\": \"string\", \"enum\": [");
            for (info.field_names, 0..) |name, index| {
                if (index != 0) try writer.writeAll(", ");
                try writer.print("\"{s}\"", .{name});
            }
            try writer.writeAll("]}");
        },
        .pointer => |info| {
            if (info.size != .slice) return error.UnsupportedType;
            // `[]const u8` e string (MSL R3); qualquer outra slice e array.
            if (info.child == u8) {
                try writer.writeAll("{\"type\": \"string\"}");
                return;
            }
            try writer.writeAll("{\"type\": \"array\", \"items\": ");
            try writeType(writer, info.child, depth + 1);
            try writer.writeAll("}");
        },
        .@"struct" => |info| {
            try writer.writeAll("{\n");
            try writeStructBody(writer, T, info, depth + 1);
            try writer.writeAll("\n");
            try indent(writer, depth);
            try writer.writeAll("}");
        },
        else => return error.UnsupportedType,
    }
}

fn writeStructBody(
    writer: *std.Io.Writer,
    comptime T: type,
    comptime info: std.lang.Type.Struct,
    depth: usize,
) Error!void {
    try indent(writer, depth);
    try writer.writeAll("\"type\": \"object\",\n");

    try indent(writer, depth);
    try writer.writeAll("\"additionalProperties\": false,\n");

    try indent(writer, depth);
    try writer.writeAll("\"properties\": {\n");

    inline for (info.field_names, 0..) |name, index| {
        try indent(writer, depth + 1);
        try writer.print("\"{s}\": ", .{name});
        try writeType(writer, info.field_types[index], depth + 1);
        if (index + 1 < info.field_names.len) try writer.writeAll(",");
        try writer.writeAll("\n");
    }

    try indent(writer, depth);
    try writer.writeAll("},\n");

    // Precedencia dos obrigatorios:
    //   1. `pub const required` no proprio tipo (explicito, espelha a spec);
    //   2. campos sem valor default (o que `std.zon.parse` de fato exige).
    try indent(writer, depth);
    try writer.writeAll("\"required\": [");
    var first = true;
    if (comptime @hasDecl(T, "required")) {
        inline for (T.required) |name| {
            if (!first) try writer.writeAll(", ");
            first = false;
            try writer.print("\"{s}\"", .{name});
        }
    } else {
        inline for (info.field_names, 0..) |name, index| {
            if (info.field_attrs[index].default_value_ptr != null) continue;
            if (!first) try writer.writeAll(", ");
            first = false;
            try writer.print("\"{s}\"", .{name});
        }
    }
    try writer.writeAll("]");
}

// ---------------------------------------------------------------------------
// Testes
// ---------------------------------------------------------------------------

test "schema do .ads e JSON valido e declara os obrigatorios" {
    const allocator = std.testing.allocator;

    var buffer: std.Io.Writer.Allocating = .init(allocator);
    defer buffer.deinit();

    try emit(&buffer.writer, model.Ads, "https://mecha.dev/schemas/mecha.ads/1", "MECHA .ads");
    const text = buffer.written();

    const parsed = try std.json.parseFromSlice(std.json.Value, allocator, text, .{});
    defer parsed.deinit();

    try std.testing.expect(parsed.value.object.get("properties") != null);
    // schema e id sao obrigatorios no .ads (ads-spec §3).
    const required = parsed.value.object.get("required").?.array;
    var has_schema = false;
    var has_id = false;
    for (required.items) |item| {
        if (std.mem.eql(u8, item.string, "schema")) has_schema = true;
        if (std.mem.eql(u8, item.string, "id")) has_id = true;
    }
    try std.testing.expect(has_schema and has_id);
}

test "schema do .gds e JSON valido e enum fechado aparece" {
    const allocator = std.testing.allocator;

    var buffer: std.Io.Writer.Allocating = .init(allocator);
    defer buffer.deinit();

    try emit(&buffer.writer, model.Gds, "https://mecha.dev/schemas/mecha.gds/1", "MECHA .gds");
    const text = buffer.written();

    const parsed = try std.json.parseFromSlice(std.json.Value, allocator, text, .{});
    defer parsed.deinit();

    try std.testing.expect(std.mem.indexOf(u8, text, "tile_sprite_scanline") != null);
    try std.testing.expect(std.mem.indexOf(u8, text, "rasterizer_programmable") != null);
}

test "campo opcional aceita null" {
    const allocator = std.testing.allocator;

    var buffer: std.Io.Writer.Allocating = .init(allocator);
    defer buffer.deinit();

    try emit(&buffer.writer, model.Ads, "https://mecha.dev/schemas/mecha.ads/1", "MECHA .ads");
    // discontinued_year e ?i32 e nao e obrigatorio.
    try std.testing.expect(std.mem.indexOf(u8, buffer.written(), "\"type\": \"null\"") != null);
}

test "emissao e deterministica" {
    const allocator = std.testing.allocator;

    var first: std.Io.Writer.Allocating = .init(allocator);
    defer first.deinit();
    var second: std.Io.Writer.Allocating = .init(allocator);
    defer second.deinit();

    try emit(&first.writer, model.Ads, "https://mecha.dev/schemas/mecha.ads/1", "MECHA .ads");
    try emit(&second.writer, model.Ads, "https://mecha.dev/schemas/mecha.ads/1", "MECHA .ads");

    try std.testing.expectEqualStrings(first.written(), second.written());
}
