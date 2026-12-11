// SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0
//! MECHA — carregamento e validacao de um alvo (`targets/<family>/mecha.ads|gds`).
//!
//! Usado por `tools/validate.zig`, `tools/plan.zig`, `tools/caps.zig` e
//! `tools/conform.zig`. Existe para nao haver quatro copias da mesma sequencia
//! (ler → parsear ZON → validar → conferir id) — e quatro lugares para esquecer.
const std = @import("std");
const model = @import("model.zig");

pub const max_file_bytes = 1 << 20;

pub const Target = struct {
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

/// Carrega `.ads` e `.gds` de `targets/<family>/`. Tudo vive na arena do chamador.
pub fn loadTarget(
    allocator: std.mem.Allocator,
    arena: std.mem.Allocator,
    io: std.Io,
    family: []const u8,
) !Target {
    const ads_path = try std.fmt.allocPrint(arena, "targets/{s}/mecha.ads", .{family});
    const gds_path = try std.fmt.allocPrint(arena, "targets/{s}/mecha.gds", .{family});

    // Arena: os bytes vivem enquanto o alvo estiver em uso (hash, header, relatorio).
    const ads_bytes = try readFile(arena, io, ads_path);
    const gds_bytes = try readFile(arena, io, gds_path);

    return .{
        .ads = try parseZon(model.Ads, allocator, arena, io, ads_path),
        .gds = try parseZon(model.Gds, allocator, arena, io, gds_path),
        .ads_bytes = ads_bytes,
        .gds_bytes = gds_bytes,
        .ads_path = ads_path,
        .gds_path = gds_path,
    };
}

/// Validacao estrutural + semantica + coerencia entre `.ads` e `.gds`.
pub fn validate(target: *const Target, report: *model.Reporter) void {
    model.validateAds(&target.ads, target.ads_path, report);
    model.validateGds(&target.gds, target.gds_path, report);
    if (!std.mem.eql(u8, target.ads.id, target.gds.target)) {
        report.add(target.gds_path, "target: \"{s}\" nao casa com o id do .ads \"{s}\"",
            .{ target.gds.target, target.ads.id });
    }
}
