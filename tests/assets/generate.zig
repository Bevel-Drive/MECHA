// SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0
//! Gera as fixtures PNG de `tests/assets/`. Rode e versione o resultado:
//!
//!     zig run tests/assets/generate.zig
//!
//! Os PNGs sao versionados; este programa existe para que qualquer um possa
//! regenera-los e conferir que os bytes nao mudaram sem motivo.
//!
//! Usa blocos DEFLATE *stored* de proposito: os bytes do arquivo ficam auditaveis a
//! olho nu e nao dependem de um compressor. O caminho de Huffman e testado pela
//! stdlib (`std.compress.flate`), nao por estas fixtures.
const std = @import("std");

const Rgb = struct { r: u8, g: u8, b: u8 };

fn chunk(out: *std.ArrayList(u8), kind: []const u8, data: []const u8, allocator: std.mem.Allocator) !void {
    var header: [4]u8 = undefined;
    std.mem.writeInt(u32, &header, @intCast(data.len), .big);
    try out.appendSlice(allocator, &header);
    try out.appendSlice(allocator, kind);
    try out.appendSlice(allocator, data);
    var crc_input = std.ArrayList(u8).empty;
    defer crc_input.deinit(allocator);
    try crc_input.appendSlice(allocator, kind);
    try crc_input.appendSlice(allocator, data);
    var crc: [4]u8 = undefined;
    std.mem.writeInt(u32, &crc, std.hash.Crc32.hash(crc_input.items), .big);
    try out.appendSlice(allocator, &crc);
}

/// zlib com um ou mais blocos stored (BTYPE=00).
fn zlibStored(out: *std.ArrayList(u8), raw: []const u8, allocator: std.mem.Allocator) !void {
    try out.appendSlice(allocator, &[_]u8{ 0x78, 0x01 });

    var offset: usize = 0;
    while (offset < raw.len) {
        const remaining = raw.len - offset;
        const take = @min(remaining, 65535);
        const final: u8 = if (offset + take >= raw.len) 1 else 0;
        try out.append(allocator, final);
        var length: [2]u8 = undefined;
        std.mem.writeInt(u16, &length, @intCast(take), .little);
        try out.appendSlice(allocator, &length);
        var inverse: [2]u8 = undefined;
        std.mem.writeInt(u16, &inverse, ~@as(u16, @intCast(take)), .little);
        try out.appendSlice(allocator, &inverse);
        try out.appendSlice(allocator, raw[offset..][0..take]);
        offset += take;
    }

    var adler: [4]u8 = undefined;
    std.mem.writeInt(u32, &adler, std.hash.Adler32.hash(raw), .big);
    try out.appendSlice(allocator, &adler);
}

fn writePng(
    allocator: std.mem.Allocator,
    io: std.Io,
    path: []const u8,
    width: u32,
    height: u32,
    color_type: u8,
    bit_depth: u8,
    palette: []const Rgb,
    trns: []const u8,
    scanlines: []const u8,
) !void {
    var out: std.ArrayList(u8) = .empty;
    defer out.deinit(allocator);

    try out.appendSlice(allocator, &[_]u8{ 0x89, 'P', 'N', 'G', '\r', '\n', 0x1A, '\n' });

    var ihdr: [13]u8 = undefined;
    std.mem.writeInt(u32, ihdr[0..4], width, .big);
    std.mem.writeInt(u32, ihdr[4..8], height, .big);
    ihdr[8] = bit_depth;
    ihdr[9] = color_type;
    ihdr[10] = 0;
    ihdr[11] = 0;
    ihdr[12] = 0;
    try chunk(&out, "IHDR", &ihdr, allocator);

    if (palette.len > 0) {
        var plte: std.ArrayList(u8) = .empty;
        defer plte.deinit(allocator);
        for (palette) |color| {
            try plte.appendSlice(allocator, &[_]u8{ color.r, color.g, color.b });
        }
        try chunk(&out, "PLTE", plte.items, allocator);
    }

    // tRNS: alfa por indice. So faz sentido em color_type 3.
    if (trns.len > 0) {
        try chunk(&out, "tRNS", trns, allocator);
    }

    var compressed: std.ArrayList(u8) = .empty;
    defer compressed.deinit(allocator);
    try zlibStored(&compressed, scanlines, allocator);
    try chunk(&out, "IDAT", compressed.items, allocator);
    try chunk(&out, "IEND", &.{}, allocator);

    const file = try std.Io.Dir.cwd().createFile(io, path, .{});
    defer file.close(io);
    try file.writeStreamingAll(io, out.items);
    std.debug.print("gerado {s} ({d}x{d}, color_type={d})\n", .{ path, width, height, color_type });
}

/// Scanline com filtro 0 (None) em cada linha.
fn withFilterNone(allocator: std.mem.Allocator, pixels: []const u8, height: u32, row_bytes: usize) ![]u8 {
    const out = try allocator.alloc(u8, @as(usize, height) * (row_bytes + 1));
    for (0..height) |row| {
        out[row * (row_bytes + 1)] = 0;
        @memcpy(
            out[row * (row_bytes + 1) + 1 ..][0..row_bytes],
            pixels[row * row_bytes ..][0..row_bytes],
        );
    }
    return out;
}

pub fn main(init: std.process.Init) !void {
    const allocator = init.gpa;
    var threaded: std.Io.Threaded = .init(allocator, .{});
    defer threaded.deinit();
    const io = threaded.io();

    // 1. RGB 8x8: gradiente conhecido (r = x*32, g = y*32, b = 0x80)
    {
        var pixels: [8 * 8 * 3]u8 = undefined;
        for (0..8) |y| {
            for (0..8) |x| {
                const base = (y * 8 + x) * 3;
                pixels[base + 0] = @intCast(x * 32);
                pixels[base + 1] = @intCast(y * 32);
                pixels[base + 2] = 0x80;
            }
        }
        const scanlines = try withFilterNone(allocator, &pixels, 8, 8 * 3);
        defer allocator.free(scanlines);
        try writePng(allocator, io, "tests/assets/rgb_8x8.png", 8, 8, 2, 8, &.{}, &.{}, scanlines);
    }

    // 2. Paleta (color_type 3), 8x8, 4 cores, indice 0 = transparencia
    {
        const palette = [_]Rgb{
            .{ .r = 0, .g = 0, .b = 0 },
            .{ .r = 255, .g = 0, .b = 0 },
            .{ .r = 0, .g = 255, .b = 0 },
            .{ .r = 0, .g = 0, .b = 255 },
        };
        var pixels: [8 * 8]u8 = undefined;
        for (0..8) |y| {
            for (0..8) |x| {
                pixels[y * 8 + x] = @intCast((x + y) % 4);
            }
        }
        const scanlines = try withFilterNone(allocator, &pixels, 8, 8);
        defer allocator.free(scanlines);
        // tRNS: indice 0 transparente, os outros opacos. Sem isto a fixture nao
        // exercita o caminho de alfa por paleta.
        const trns = [_]u8{ 0, 255, 255, 255 };
        try writePng(allocator, io, "tests/assets/indexed_8x8.png", 8, 8, 3, 8, &palette, &trns, scanlines);
    }

    // 3. RGBA 8x8: xadrez com alpha 0 nos pixels pares
    {
        var pixels: [8 * 8 * 4]u8 = undefined;
        for (0..8) |y| {
            for (0..8) |x| {
                const base = (y * 8 + x) * 4;
                const transparent = (x + y) % 2 == 0;
                pixels[base + 0] = @intCast(x * 30);
                pixels[base + 1] = @intCast(y * 30);
                pixels[base + 2] = 0x40;
                pixels[base + 3] = if (transparent) 0 else 255;
            }
        }
        const scanlines = try withFilterNone(allocator, &pixels, 8, 8 * 4);
        defer allocator.free(scanlines);
        try writePng(allocator, io, "tests/assets/rgba_8x8.png", 8, 8, 6, 8, &.{}, &.{}, scanlines);
    }

    // 4. RGB 16x8: dois tiles lado a lado
    {
        var pixels: [16 * 8 * 3]u8 = undefined;
        for (0..8) |y| {
            for (0..16) |x| {
                const base = (y * 16 + x) * 3;
                pixels[base + 0] = if (x < 8) 0xFF else 0x00;
                pixels[base + 1] = @intCast(y * 32);
                pixels[base + 2] = @intCast(x * 16);
            }
        }
        const scanlines = try withFilterNone(allocator, &pixels, 8, 16 * 3);
        defer allocator.free(scanlines);
        try writePng(allocator, io, "tests/assets/rgb_16x8.png", 16, 8, 2, 8, &.{}, &.{}, scanlines);
    }
}
