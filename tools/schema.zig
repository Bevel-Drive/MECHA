// SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0
//! MECHA — `mecha schema emit`: gera JSON Schema a partir de src/build/model.zig.
//!
//! Uso: mecha-schema [diretorio-de-saida]   (default: build/schema)
//!
//! A saida e artefato: existe para autocomplete de editor, nao e versionada e nao
//! substitui o modelo. Ver docs/adr/0008-formatos-e-stack-fechada.md.

const std = @import("std");
const mecha = @import("mecha_build");
const model = mecha.model;
const emit_schema = mecha.schema;

const documents = [_]struct {
    path: []const u8,
    schema_id: []const u8,
    title: []const u8,
    root: type,
}{
    .{
        .path = "mecha.ads.schema.json",
        .schema_id = "https://mecha.dev/schemas/mecha.ads/1",
        .title = "MECHA Architectural Data Structure v1 (.ads)",
        .root = model.Ads,
    },
    .{
        .path = "mecha.gds.schema.json",
        .schema_id = "https://mecha.dev/schemas/mecha.gds/1",
        .title = "MECHA Graphical Data Structure v1 (.gds)",
        .root = model.Gds,
    },
};

pub fn main(init: std.process.Init) !u8 {
    const allocator = init.gpa;

    var threaded: std.Io.Threaded = .init(allocator, .{});
    defer threaded.deinit();
    const io = threaded.io();

    var out_buffer: [4096]u8 = undefined;
    var out_file = std.Io.File.stdout().writer(io, &out_buffer);
    const out = &out_file.interface;

    var argument_iterator = std.process.Args.Iterator.init(init.minimal.args);
    defer argument_iterator.deinit();
    _ = argument_iterator.next(); // argv[0]
    const directory = argument_iterator.next() orelse "build/schema";

    const cwd = std.Io.Dir.cwd();
    try cwd.createDirPath(io, directory);

    inline for (documents) |document| {
        const path = try std.fmt.allocPrint(allocator, "{s}/{s}", .{ directory, document.path });
        defer allocator.free(path);

        const file = try cwd.createFile(io, path, .{});
        defer file.close(io);

        var file_buffer: [16384]u8 = undefined;
        var writer = file.writer(io, &file_buffer);
        try emit_schema.emit(&writer.interface, document.root, document.schema_id, document.title);
        try writer.interface.flush();

        try out.print("gerado {s}\n", .{path});
    }

    try out.print("\nartefato para editores. fonte de verdade: src/build/model.zig\n", .{});
    try out.flush();
    return 0;
}
