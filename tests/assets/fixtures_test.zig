// SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0
//! Testes do pipeline contra as fixtures PNG reais de `tests/assets/`.
//!
//! As fixtures sao arquivos versionados e validaveis por qualquer ferramenta externa
//! (`file tests/assets/*.png` reporta dimensao, color type e bit depth). Os PNGs usam
//! blocos DEFLATE *stored*, entao os bytes sao auditaveis — ver `generate.zig`.
const std = @import("std");
const tool = @import("mecha_tool");

const rgb_8x8 = @embedFile("rgb_8x8.png");
const indexed_8x8 = @embedFile("indexed_8x8.png");
const rgba_8x8 = @embedFile("rgba_8x8.png");
const rgb_16x8 = @embedFile("rgb_16x8.png");

test "decodifica RGB 8x8 com pixels conhecidos" {
    const allocator = std.testing.allocator;
    const image = try tool.png.decode(allocator, rgb_8x8);
    defer allocator.free(image.pixels);

    try std.testing.expectEqual(@as(u32, 8), image.width);
    try std.testing.expectEqual(@as(u32, 8), image.height);
    try std.testing.expectEqual(tool.png.ColorType.rgb, image.source_color_type);

    // (0,0) = (0, 0, 0x80); (7,0) = (224, 0, 0x80); (0,7) = (0, 224, 0x80)
    try std.testing.expectEqualSlices(u8, &[_]u8{ 0, 0, 0x80, 255 }, image.pixels[0..4]);
    try std.testing.expectEqualSlices(u8, &[_]u8{ 224, 0, 0x80, 255 }, image.pixels[7 * 4 .. 7 * 4 + 4]);
    try std.testing.expectEqualSlices(u8, &[_]u8{ 0, 224, 0x80, 255 }, image.pixels[(7 * 8) * 4 .. (7 * 8) * 4 + 4]);
}

test "decodifica paleta 8x8 e indice 0 vira transparente" {
    const allocator = std.testing.allocator;
    const image = try tool.png.decode(allocator, indexed_8x8);
    defer allocator.free(image.pixels);

    try std.testing.expectEqual(tool.png.ColorType.palette, image.source_color_type);

    // (0,0) indice 0 -> alpha 0; (1,0) indice 1 -> vermelho opaco
    try std.testing.expectEqual(@as(u8, 0), image.pixels[3]);
    try std.testing.expectEqualSlices(u8, &[_]u8{ 255, 0, 0, 255 }, image.pixels[4..8]);
    // (2,0) indice 2 -> verde
    try std.testing.expectEqualSlices(u8, &[_]u8{ 0, 255, 0, 255 }, image.pixels[8..12]);
}

test "decodifica RGBA 8x8 preservando alpha" {
    const allocator = std.testing.allocator;
    const image = try tool.png.decode(allocator, rgba_8x8);
    defer allocator.free(image.pixels);

    try std.testing.expectEqual(tool.png.ColorType.rgba, image.source_color_type);
    try std.testing.expectEqual(@as(u8, 0), image.pixels[3]); // (0,0) transparente
    try std.testing.expectEqual(@as(u8, 255), image.pixels[7]); // (1,0) opaco
}

test "16x8 gera dois tiles e o segundo comeca no pixel 8" {
    const allocator = std.testing.allocator;
    const image = try tool.png.decode(allocator, rgb_16x8);
    defer allocator.free(image.pixels);

    try std.testing.expectEqual(@as(u32, 16), image.width);

    const quantized = try tool.quantize.quantize(allocator, image.pixels, 16 * 8, 16, false);
    defer allocator.free(quantized.palette);
    defer allocator.free(quantized.indices);

    const result = try tool.tilepack.pack(allocator, quantized.indices, 16, 8, 4, .chunky, &.{});
    defer allocator.free(result.bytes);

    try std.testing.expectEqual(@as(u32, 2), result.tile_count);
    try std.testing.expectEqual(@as(usize, 64), result.bytes.len);
}

test "pipeline completo produz .mts que se le de volta" {
    const allocator = std.testing.allocator;
    const image = try tool.png.decode(allocator, indexed_8x8);
    defer allocator.free(image.pixels);

    const quantized = try tool.quantize.quantize(allocator, image.pixels, 64, 16, true);
    defer allocator.free(quantized.palette);
    defer allocator.free(quantized.indices);

    const tiles = try tool.tilepack.pack(allocator, quantized.indices, 8, 8, 4, .planar, &.{ 0, 1, 2, 3 });
    defer allocator.free(tiles.bytes);

    const bytes = try tool.asset_format.write(allocator, .{
        .tile_format = .planar,
        .bits_per_pixel = 4,
        .plane_count = 4,
        .tile_width = 8,
        .tile_height = 8,
        .tile_count = tiles.tile_count,
        .palette = quantized.palette,
        .payload = tiles.bytes,
    });
    defer allocator.free(bytes);

    const parsed = try tool.asset_format.parse(allocator, bytes);
    defer allocator.free(parsed.palette);

    try std.testing.expectEqual(@as(u32, 1), parsed.tile_count);
    try std.testing.expectEqual(tool.asset_format.TileFormat.planar, parsed.tile_format);
    try std.testing.expect(parsed.palette.len >= 4);
}
