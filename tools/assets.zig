// SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0
//! MECHA — `mecha assets`: empacota PNGs em `.mts` no formato que o `.gds` declara.
//!
//! Uso:
//!   mecha-assets [target-id] [--dir <png-dir>]
//!
//! Saida: build/<family>/assets/<nome>.mts
//! Exit:  0 ok · 1 erro de asset · 2 alvo/diretorio inexistente
//!
//! Norma: docs/specs/gds-spec.md §3.2-3.3, prompts/codex/S4-asset-pipeline.md
//!
//! Alvo sem pipeline de tiles (`rasterizer_*`) nao gera `.mts`: avisa e segue.
const std = @import("std");
const mecha = @import("mecha_build");
const tool = @import("mecha_tool");
const model = mecha.model;
const loader = mecha.loader;
const resolver = mecha.resolver;

const max_file_bytes = 32 << 20;

fn readAll(allocator: std.mem.Allocator, io: std.Io, path: []const u8) ![]u8 {
    return std.Io.Dir.cwd().readFileAlloc(io, path, allocator, .limited(max_file_bytes));
}

const TilesConfig = struct {
    format: tool.tilepack.Format,
    bits_per_pixel: u8,
    plane_count: u8,
    plane_order: []const u16,
    palette_entries: u16,
    reserve_transparent: bool,
};

fn tilesConfig(gds: *const model.Gds) ?TilesConfig {
    const tiles = gds.tiles orelse return null;
    const format: tool.tilepack.Format = switch (tiles.format) {
        .planar => .planar,
        .chunky => .chunky,
        // `packed` nao tem mapeamento no empacotador (ver issues-backlog).
        .@"packed" => return null,
    };
    if (tiles.bits_per_pixel != 4 and tiles.bits_per_pixel != 8) return null;

    const declared: u16 = if (gds.color.palette) |palette| @intCast(@min(palette.entries, 256)) else 16;
    const limit: u16 = @intCast(@as(u32, 1) << @intCast(tiles.bits_per_pixel));

    return .{
        .format = format,
        .bits_per_pixel = tiles.bits_per_pixel,
        .plane_count = tiles.bits_per_pixel,
        .plane_order = if (format == .planar) tiles.plane_order else &.{},
        .palette_entries = @min(declared, limit),
        .reserve_transparent = if (gds.color.palette) |palette| palette.index_zero_is_transparent else false,
    };
}

fn stem(allocator: std.mem.Allocator, name: []const u8) ![]const u8 {
    if (std.mem.lastIndexOfScalar(u8, name, '.')) |dot| return allocator.dupe(u8, name[0..dot]);
    return allocator.dupe(u8, name);
}

fn runOne(
    allocator: std.mem.Allocator,
    io: std.Io,
    out: *std.Io.Writer,
    err: *std.Io.Writer,
    family: []const u8,
    png_dir: []const u8,
) !bool {
    var arena_state: std.heap.ArenaAllocator = .init(allocator);
    defer arena_state.deinit();
    const arena = arena_state.allocator();

    const target = loader.loadTarget(allocator, arena, io, family) catch |load_error| {
        try err.print("erro: {s}: {s}\n", .{ family, @errorName(load_error) });
        return false;
    };

    var report: model.Reporter = .{};
    loader.validate(&target, &report);
    if (report.hasErrors()) {
        for (report.items[0..report.count]) |diag| {
            try err.print("ERRO {s}: {s}\n", .{ diag.file(), diag.text() });
        }
        return false;
    }

    const config = tilesConfig(&target.gds) orelse {
        try out.print("[{s}] sem pipeline de tiles (pipeline_model {s}): nada a empacotar\n", .{
            family,
            @tagName(target.gds.video.pipeline_model),
        });
        return true;
    };

    var directory = std.Io.Dir.cwd().openDir(io, png_dir, .{ .iterate = true }) catch {
        try err.print("erro: diretorio de PNGs \"{s}\" nao encontrado\n", .{png_dir});
        return false;
    };
    defer directory.close(io);

    const output_dir = try std.fmt.allocPrint(arena, "build/{s}/assets", .{resolver.familyOf(target.ads.id)});
    try std.Io.Dir.cwd().createDirPath(io, output_dir);

    var packed_count: u32 = 0;
    var entries = directory.iterate();
    while (try entries.next(io)) |entry| {
        if (entry.kind != .file) continue;
        if (!std.mem.endsWith(u8, entry.name, ".png")) continue;

        const input_path = try std.fmt.allocPrint(arena, "{s}/{s}", .{ png_dir, entry.name });
        const bytes = readAll(allocator, io, input_path) catch |read_error| {
            try err.print("erro: {s}: {s}\n", .{ input_path, @errorName(read_error) });
            return false;
        };
        defer allocator.free(bytes);

        const image = tool.png.decode(allocator, bytes) catch |decode_error| {
            try err.print("erro: {s}: {s}\n", .{ input_path, @errorName(decode_error) });
            return false;
        };
        defer allocator.free(image.pixels);

        if (image.width % 8 != 0 or image.height % 8 != 0) {
            // Empacotamento exige multiplo de 8; recusar e melhor que cortar em silencio.
            try err.print("erro: {s}: {d}x{d} nao e multiplo de 8x8\n", .{
                input_path, image.width, image.height,
            });
            return false;
        }

        const pixel_count = @as(usize, image.width) * image.height;
        const quantized = tool.quantize.quantize(
            allocator,
            image.pixels,
            pixel_count,
            config.palette_entries,
            config.reserve_transparent,
        ) catch |quantize_error| {
            try err.print("erro: {s}: quantizacao: {s}\n", .{ input_path, @errorName(quantize_error) });
            return false;
        };
        defer allocator.free(quantized.palette);
        defer allocator.free(quantized.indices);

        const tiles = tool.tilepack.pack(
            allocator,
            quantized.indices,
            image.width,
            image.height,
            config.bits_per_pixel,
            config.format,
            config.plane_order,
        ) catch |pack_error| {
            try err.print("erro: {s}: empacotamento: {s}\n", .{ input_path, @errorName(pack_error) });
            return false;
        };
        defer allocator.free(tiles.bytes);

        const asset_bytes = try tool.asset_format.write(allocator, .{
            .tile_format = if (config.format == .planar) .planar else .chunky,
            .bits_per_pixel = config.bits_per_pixel,
            .plane_count = config.plane_count,
            .tile_width = 8,
            .tile_height = 8,
            .tile_count = tiles.tile_count,
            .palette = quantized.palette,
            .payload = tiles.bytes,
        });
        defer allocator.free(asset_bytes);

        const base = try stem(arena, entry.name);
        const output_path = try std.fmt.allocPrint(arena, "{s}/{s}.mts", .{ output_dir, base });
        const file = try std.Io.Dir.cwd().createFile(io, output_path, .{});
        defer file.close(io);
        try file.writeStreamingAll(io, asset_bytes);

        try out.print("[{s}] {s} -> {s} ({d} tile(s), {d} cor(es))\n", .{
            family, entry.name, output_path, tiles.tile_count, quantized.palette.len,
        });
        packed_count += 1;
    }

    if (packed_count == 0) {
        try out.print("[{s}] nenhum .png em \"{s}\"\n", .{ family, png_dir });
    }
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

    var target_id: ?[]const u8 = null;
    var png_dir: []const u8 = "assets";
    while (argument_iterator.next()) |argument| {
        if (std.mem.eql(u8, argument, "--dir")) {
            png_dir = argument_iterator.next() orelse {
                try err.print("erro: --dir exige um caminho\n", .{});
                try err.flush();
                return 2;
            };
        } else {
            target_id = argument;
        }
    }

    var arena_state: std.heap.ArenaAllocator = .init(allocator);
    defer arena_state.deinit();
    const arena = arena_state.allocator();

    var failed: u32 = 0;
    if (target_id) |id| {
        if (!try runOne(allocator, io, out, err, resolver.familyOf(id), png_dir)) failed += 1;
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
            if (!try runOne(allocator, io, out, err, name, png_dir)) failed += 1;
        }
    }

    try out.flush();
    try err.flush();

    if (failed > 0) {
        try err.print("{d} alvo(s) com erro de asset\n", .{failed});
        return 1;
    }
    return 0;
}
