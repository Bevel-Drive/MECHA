// SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0
//! MECHA — quantizacao de paleta por median cut, em aritmetica INTEIRA.
//!
//! Norma: docs/specs/gds-spec.md §3.2 (`quantization.method: median_cut`),
//!        docs/specs/abi-spec.md R12 (`float` so existe com FPU IEEE-754).
//!
//! Por que nao usar `f32`: o pipeline roda no host, mas o RESULTADO e versionado como
//! golden. Media em ponto flutuante muda de resultado entre x86-64 e ARM64 em casos de
//! arredondamento, e um golden que muda por arquitetura nao serve para nada.
//! Aqui toda media e `soma / contagem` em inteiros.
const std = @import("std");
const png = @import("png.zig");

/// Uma unica definicao de cor no pipeline: `png.Rgb`. Duas structs identicas em
/// arquivos diferentes sao tipos diferentes em Zig, e o erro so aparece no uso.
pub const Rgb = png.Rgb;

pub const Result = struct {
    palette: []Rgb,
    /// Um indice por pixel, na ordem de leitura.
    indices: []u8,
};

const Color = struct {
    r: u8,
    g: u8,
    b: u8,
    count: u32,

    fn packedRgb(self: Color) u32 {
        return (@as(u32, self.r) << 16) | (@as(u32, self.g) << 8) | self.b;
    }
};

const Box = struct {
    start: usize,
    end: usize,
};

fn channelValue(color: Color, channel: u8) u8 {
    return switch (channel) {
        0 => color.r,
        1 => color.g,
        else => color.b,
    };
}

fn channelRange(colors: []const Color, box: Box, channel: u8) u8 {
    var lo: u8 = 255;
    var hi: u8 = 0;
    for (colors[box.start..box.end]) |color| {
        const value = channelValue(color, channel);
        if (value < lo) lo = value;
        if (value > hi) hi = value;
    }
    return hi - lo;
}

fn widestChannel(colors: []const Color, box: Box) struct { channel: u8, range: u8 } {
    var best_channel: u8 = 0;
    var best_range: u8 = 0;
    var channel: u8 = 0;
    while (channel < 3) : (channel += 1) {
        const range = channelRange(colors, box, channel);
        if (range > best_range) {
            best_range = range;
            best_channel = channel;
        }
    }
    return .{ .channel = best_channel, .range = best_range };
}

fn totalCount(colors: []const Color, box: Box) u32 {
    var total: u32 = 0;
    for (colors[box.start..box.end]) |color| total += color.count;
    return total;
}

fn averageColor(colors: []const Color, box: Box) Rgb {
    var sum_r: u64 = 0;
    var sum_g: u64 = 0;
    var sum_b: u64 = 0;
    var total: u64 = 0;
    for (colors[box.start..box.end]) |color| {
        const weight: u64 = color.count;
        sum_r += @as(u64, color.r) * weight;
        sum_g += @as(u64, color.g) * weight;
        sum_b += @as(u64, color.b) * weight;
        total += weight;
    }
    if (total == 0) return .{ .r = 0, .g = 0, .b = 0 };
    return .{
        .r = @intCast((sum_r + total / 2) / total),
        .g = @intCast((sum_g + total / 2) / total),
        .b = @intCast((sum_b + total / 2) / total),
    };
}

const SortContext = struct { channel: u8 };

fn lessByChannel(context: SortContext, a: Color, b: Color) bool {
    const va = channelValue(a, context.channel);
    const vb = channelValue(b, context.channel);
    if (va != vb) return va < vb;
    return a.packedRgb() < b.packedRgb();
}

/// Median cut inteiro. `max_colors` inclui o indice transparente quando reservado.
pub fn quantize(
    allocator: std.mem.Allocator,
    pixels_rgba: []const u8,
    pixel_count: usize,
    max_colors: u16,
    reserve_transparent: bool,
) !Result {
    const reserved: usize = if (reserve_transparent) 1 else 0;
    const available: usize = @max(1, @as(usize, max_colors) - reserved);

    // --- 1. cores unicas com contagem ---
    var histogram: std.AutoHashMap(u32, u32) = .init(allocator);
    defer histogram.deinit();

    var pixel: usize = 0;
    while (pixel < pixel_count) : (pixel += 1) {
        const base = pixel * 4;
        const alpha = pixels_rgba[base + 3];
        if (reserve_transparent and alpha < 128) continue;

        const key = (@as(u32, pixels_rgba[base]) << 16) |
            (@as(u32, pixels_rgba[base + 1]) << 8) |
            pixels_rgba[base + 2];
        const entry = try histogram.getOrPut(key);
        if (entry.found_existing) {
            entry.value_ptr.* += 1;
        } else {
            entry.value_ptr.* = 1;
        }
    }

    var colors = try allocator.alloc(Color, histogram.count());
    defer allocator.free(colors);
    {
        var index: usize = 0;
        var iterator = histogram.iterator();
        while (iterator.next()) |entry| : (index += 1) {
            const key = entry.key_ptr.*;
            colors[index] = .{
                .r = @intCast((key >> 16) & 0xFF),
                .g = @intCast((key >> 8) & 0xFF),
                .b = @intCast(key & 0xFF),
                .count = entry.value_ptr.*,
            };
        }
        // Ordem canonica: independente da iteracao do hash map.
        std.sort.pdq(Color, colors, {}, struct {
            fn less(_: void, a: Color, b: Color) bool {
                return a.packedRgb() < b.packedRgb();
            }
        }.less);
    }

    if (colors.len == 0) {
        // Imagem totalmente transparente (ou vazia).
        const palette = try allocator.alloc(Rgb, reserved);
        for (palette) |*entry| entry.* = .{ .r = 0, .g = 0, .b = 0 };
        // `alloc` nao zera: sem o memset os indices saiam com lixo de heap e o
        // golden mudava entre execucoes. Todo pixel transparente e indice 0.
        const indices = try allocator.alloc(u8, pixel_count);
        @memset(indices, 0);
        return .{ .palette = palette, .indices = indices };
    }

    // --- 2. median cut ---
    var boxes: std.ArrayList(Box) = .empty;
    defer boxes.deinit(allocator);
    try boxes.append(allocator, .{ .start = 0, .end = colors.len });

    while (boxes.items.len < available) {
        // Escolhe a caixa com maior intervalo; empate pela menor posicao (determinismo).
        var chosen: ?usize = null;
        var chosen_range: u8 = 0;
        for (boxes.items, 0..) |box, index| {
            if (box.end - box.start < 2) continue;
            const widest = widestChannel(colors, box);
            if (widest.range == 0) continue;
            if (widest.range > chosen_range) {
                chosen_range = widest.range;
                chosen = index;
            }
        }
        const index = chosen orelse break;
        const box = boxes.items[index];
        const channel = widestChannel(colors, box).channel;

        std.sort.pdq(Color, colors[box.start..box.end], SortContext{ .channel = channel }, lessByChannel);

        // Divide na mediana por CONTAGEM (mediana de area distorce com cor repetida).
        const half = totalCount(colors, box) / 2;
        var accumulated: u32 = 0;
        var split = box.start + 1;
        var cursor = box.start;
        while (cursor + 1 < box.end) : (cursor += 1) {
            accumulated += colors[cursor].count;
            split = cursor + 1;
            if (accumulated >= half) break;
        }
        if (split <= box.start) split = box.start + 1;
        if (split >= box.end) split = box.end - 1;

        boxes.items[index] = .{ .start = box.start, .end = split };
        try boxes.append(allocator, .{ .start = split, .end = box.end });
    }

    // --- 3. paleta ---
    const palette = try allocator.alloc(Rgb, reserved + boxes.items.len);
    if (reserve_transparent) palette[0] = .{ .r = 0, .g = 0, .b = 0 };
    for (boxes.items, 0..) |box, index| {
        palette[reserved + index] = averageColor(colors, box);
    }

    // --- 4. mapeamento por distancia quadratica (inteiros) ---
    const indices = try allocator.alloc(u8, pixel_count);
    errdefer allocator.free(indices);

    pixel = 0;
    while (pixel < pixel_count) : (pixel += 1) {
        const base = pixel * 4;
        const alpha = pixels_rgba[base + 3];
        if (reserve_transparent and alpha < 128) {
            indices[pixel] = 0;
            continue;
        }

        const r = pixels_rgba[base];
        const g = pixels_rgba[base + 1];
        const b = pixels_rgba[base + 2];

        var best: u8 = @intCast(reserved);
        var best_distance: u32 = std.math.maxInt(u32);
        var index: usize = reserved;
        while (index < palette.len) : (index += 1) {
            const dr = @as(i32, r) - @as(i32, palette[index].r);
            const dg = @as(i32, g) - @as(i32, palette[index].g);
            const db = @as(i32, b) - @as(i32, palette[index].b);
            const distance: u32 = @intCast(dr * dr + dg * dg + db * db);
            if (distance < best_distance) {
                best_distance = distance;
                best = @intCast(index);
            }
        }
        indices[pixel] = best;
    }

    return .{ .palette = palette, .indices = indices };
}

// ---------------------------------------------------------------------------
// Testes
// ---------------------------------------------------------------------------

test "imagem de uma cor gera paleta de um item" {
    const allocator = std.testing.allocator;
    const pixels = [_]u8{ 10, 20, 30, 255, 10, 20, 30, 255 };
    const result = try quantize(allocator, &pixels, 2, 16, false);
    defer allocator.free(result.palette);
    defer allocator.free(result.indices);

    try std.testing.expectEqual(@as(usize, 1), result.palette.len);
    try std.testing.expectEqual(@as(u8, 10), result.palette[0].r);
    try std.testing.expectEqualSlices(u8, &[_]u8{ 0, 0 }, result.indices);
}

test "indice zero e reservado para transparencia" {
    const allocator = std.testing.allocator;
    const pixels = [_]u8{
        10, 20, 30, 255,
        99, 99, 99, 0,
    };
    const result = try quantize(allocator, &pixels, 2, 16, true);
    defer allocator.free(result.palette);
    defer allocator.free(result.indices);

    try std.testing.expectEqual(@as(u8, 0), result.indices[1]);
    try std.testing.expectEqual(@as(u8, 0), result.palette[0].r);
    try std.testing.expectEqual(@as(u8, 1), result.indices[0]);
}

test "quantizacao e deterministica" {
    const allocator = std.testing.allocator;
    var pixels: [64 * 4]u8 = undefined;
    for (0..64) |index| {
        pixels[index * 4 + 0] = @intCast((index * 7) % 256);
        pixels[index * 4 + 1] = @intCast((index * 13) % 256);
        pixels[index * 4 + 2] = @intCast((index * 29) % 256);
        pixels[index * 4 + 3] = 255;
    }

    const first = try quantize(allocator, &pixels, 64, 8, false);
    defer allocator.free(first.palette);
    defer allocator.free(first.indices);
    const second = try quantize(allocator, &pixels, 64, 8, false);
    defer allocator.free(second.palette);
    defer allocator.free(second.indices);

    try std.testing.expectEqualSlices(u8, first.indices, second.indices);
    try std.testing.expectEqual(first.palette.len, second.palette.len);
    for (first.palette, second.palette) |a, b| {
        try std.testing.expectEqual(a.r, b.r);
        try std.testing.expectEqual(a.g, b.g);
        try std.testing.expectEqual(a.b, b.b);
    }
}

test "numero de cores nao excede o pedido" {
    const allocator = std.testing.allocator;
    var pixels: [256 * 4]u8 = undefined;
    for (0..256) |index| {
        pixels[index * 4 + 0] = @intCast(index);
        pixels[index * 4 + 1] = @intCast(255 - index);
        pixels[index * 4 + 2] = @intCast(index / 2);
        pixels[index * 4 + 3] = 255;
    }
    const result = try quantize(allocator, &pixels, 256, 16, false);
    defer allocator.free(result.palette);
    defer allocator.free(result.indices);
    try std.testing.expect(result.palette.len <= 16);
}
