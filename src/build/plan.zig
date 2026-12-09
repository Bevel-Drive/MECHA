// SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0
//! MECHA — `ToolchainPlan`: contrato entre resolucao e execucao.
//!
//! Norma: docs/specs/build-plan.md e docs/adr/0007-gerar-build-nao-implementar.md
//!
//! O plano e FUNCAO PURA de (.ads, .gds, perfil, plan_version). Nao le o sistema de
//! arquivos, nao consulta PATH, nao faz glob. Expansao de glob e descoberta de binario
//! sao trabalho do EMISSOR (backend direct/ninja) — e por isso que a resolucao e
//! testavel por snapshot e reproduzivel byte a byte.
const std = @import("std");

pub const plan_version: u8 = 1;

pub const Profile = enum { debug, release, conformance };

pub const Language = enum { c, assembly, zig };

pub const SourceOrigin = enum { core, ral, game, tool };

/// Conjunto de fontes declarado como padrao; o emissor expande.
pub const SourceSet = struct {
    pattern: []const u8,
    language: Language,
    origin: SourceOrigin,
};

pub const ToolProgram = struct {
    role: []const u8,
    /// Nome do executavel derivado da familia de toolchain + target triple.
    binary: []const u8,
    version_pin: ?[]const u8,
    /// true quando existe pin declarado. Descoberta real de versao e do emissor.
    pin_ok: bool,
};

pub const Define = struct {
    name: []const u8,
    value: []const u8,
};

pub const ArtifactPlan = struct {
    id: []const u8,
    kind: []const u8,
    path: []const u8,
    endianness: ?[]const u8,
    pad_to_alignment: ?u16,
    pad_byte: ?u8,
};

pub const Plan = struct {
    plan_version: u8 = plan_version,
    target: []const u8,
    profile: Profile,
    status: []const u8,
    source_abi: []const u8,
    binary_abi: []const u8,
    c_standard: []const u8,
    freestanding: bool,
    caps_hash: []const u8,

    toolchain_family: []const u8,
    target_triple: []const u8,
    programs: []const ToolProgram,

    compiler_flags: []const []const u8,
    linker_flags: []const []const u8,
    linker_script: []const u8,
    startup_source: []const u8,

    defines: []const Define,
    include_paths: []const []const u8,
    sources: []const SourceSet,
    artifacts: []const ArtifactPlan,
};

// ---------------------------------------------------------------------------
// Serializacao ZON (deterministica, sem dependencia de formatacao externa)
// ---------------------------------------------------------------------------

fn writeString(writer: *std.Io.Writer, text: []const u8) !void {
    try writer.writeByte('"');
    for (text) |byte| {
        switch (byte) {
            '"' => try writer.writeAll("\\\""),
            '\\' => try writer.writeAll("\\\\"),
            '\n' => try writer.writeAll("\\n"),
            '\t' => try writer.writeAll("\\t"),
            else => {
                if (byte < 0x20) {
                    try writer.print("\\x{X:0>2}", .{byte});
                } else {
                    try writer.writeByte(byte);
                }
            },
        }
    }
    try writer.writeByte('"');
}

fn writeStringList(
    writer: *std.Io.Writer,
    name: []const u8,
    items: []const []const u8,
    indent_level: usize,
) !void {
    for (0..indent_level) |_| try writer.writeAll("    ");
    try writer.print(".{s} = .{{", .{name});
    for (items, 0..) |item, index| {
        if (index != 0) try writer.writeAll(",");
        try writer.writeAll(" ");
        try writeString(writer, item);
    }
    try writer.writeAll(" },\n");
}

/// Serializa o plano em ZON. Mesma entrada ⇒ mesmos bytes.
pub fn writeZon(writer: *std.Io.Writer, plan: *const Plan) !void {
    try writer.writeAll(".{\n");
    try writer.print("    .plan_version = {d},\n", .{plan.plan_version});
    try writer.writeAll("    .target = ");
    try writeString(writer, plan.target);
    try writer.print(",\n    .profile = .{s},\n", .{@tagName(plan.profile)});
    try writer.writeAll("    .status = ");
    try writeString(writer, plan.status);
    try writer.writeAll(",\n");

    try writer.writeAll("    .source_abi = ");
    try writeString(writer, plan.source_abi);
    try writer.writeAll(",\n    .binary_abi = ");
    try writeString(writer, plan.binary_abi);
    try writer.writeAll(",\n");

    try writer.writeAll("    .c_standard = ");
    try writeString(writer, plan.c_standard);
    try writer.print(",\n    .freestanding = {s},\n", .{if (plan.freestanding) "true" else "false"});

    try writer.writeAll("    .caps_hash = ");
    try writeString(writer, plan.caps_hash);
    try writer.writeAll(",\n\n");

    try writer.writeAll("    .toolchain = .{\n");
    try writer.writeAll("        .family = ");
    try writeString(writer, plan.toolchain_family);
    try writer.writeAll(",\n        .target_triple = ");
    try writeString(writer, plan.target_triple);
    try writer.writeAll(",\n        .programs = .{\n");
    for (plan.programs) |program| {
        try writer.writeAll("            .{ .role = ");
        try writeString(writer, program.role);
        try writer.writeAll(", .binary = ");
        try writeString(writer, program.binary);
        try writer.writeAll(", .version_pin = ");
        if (program.version_pin) |pin| {
            try writeString(writer, pin);
        } else {
            try writer.writeAll("null");
        }
        try writer.print(", .pin_ok = {s} }},\n", .{if (program.pin_ok) "true" else "false"});
    }
    try writer.writeAll("        },\n    },\n\n");

    try writeStringList(writer, "compiler_flags", plan.compiler_flags, 1);
    try writeStringList(writer, "linker_flags", plan.linker_flags, 1);

    try writer.writeAll("    .linker_script = ");
    try writeString(writer, plan.linker_script);
    try writer.writeAll(",\n    .startup_source = ");
    try writeString(writer, plan.startup_source);
    try writer.writeAll(",\n\n");

    try writer.writeAll("    .defines = .{\n");
    for (plan.defines) |define| {
        try writer.writeAll("        .{ .name = ");
        try writeString(writer, define.name);
        try writer.writeAll(", .value = ");
        try writeString(writer, define.value);
        try writer.writeAll(" },\n");
    }
    try writer.writeAll("    },\n");

    try writeStringList(writer, "include_paths", plan.include_paths, 1);

    try writer.writeAll("    .sources = .{\n");
    for (plan.sources) |source| {
        try writer.writeAll("        .{ .pattern = ");
        try writeString(writer, source.pattern);
        try writer.print(", .language = .{s}, .origin = .{s} }},\n", .{
            @tagName(source.language),
            @tagName(source.origin),
        });
    }
    try writer.writeAll("    },\n\n");

    try writer.writeAll("    .artifacts = .{\n");
    for (plan.artifacts) |artifact| {
        try writer.writeAll("        .{ .id = ");
        try writeString(writer, artifact.id);
        try writer.writeAll(", .kind = ");
        try writeString(writer, artifact.kind);
        try writer.writeAll(", .path = ");
        try writeString(writer, artifact.path);
        if (artifact.endianness) |endianness| {
            try writer.writeAll(", .endianness = ");
            try writeString(writer, endianness);
        }
        if (artifact.pad_to_alignment) |pad| {
            try writer.print(", .pad_to_alignment = {d}", .{pad});
        }
        if (artifact.pad_byte) |byte| {
            try writer.print(", .pad_byte = {d}", .{byte});
        }
        try writer.writeAll(" },\n");
    }
    try writer.writeAll("    },\n}\n");
}
