// SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0
//! MECHA — empacotamento de tiles nos formatos que o `.gds` declara.
//!
//! Norma: docs/specs/gds-spec.md §3.3 (`tiles.format`: planar / chunky / packed).
//!
//! Planar e o formato de NES/SNES/Genesis: um bit por plano, todos os pixels daquele
//! plano juntos. Chunky e o de GBA/PC: pixels contiguos, N bits por pixel.
//! Trocar os dois "quase funciona" e produz imagem embaralhada no hardware — por isso
//! o teste compara bytes literais, nao "nao lancou erro".
const std = @import("std");

pub const Format = enum { planar, chunky };

pub const tile_width: usize = 8;
pub const tile_height: usize = 8;

pub const Packed = struct {
    bytes: []u8,
    tile_count: u32,
};

pub const Error = error{
    InvalidDimensions,
    UnsupportedBitsPerPixel,
    InvalidPlaneOrder,
    OutOfMemory,
};

fn bytesPerChunkyTile(bits_per_pixel: u8) Error!usize {
    return switch (bits_per_pixel) {
        // 1 e 2 bpp chunky nao estao implementados em `packChunky`. Aceitar aqui
        // fazia o erro aparecer DEPOIS de alocar (ver issues-backlog).
        4 => 32,
        8 => 64,
        else => error.UnsupportedBitsPerPixel,
    };
}

/// Empacota `indices` (um por pixel, largura x altura) em tiles de 8x8, em ordem de
/// leitura (linha de tiles, depois coluna).
pub fn pack(
    allocator: std.mem.Allocator,
    indices: []const u8,
    width: usize,
    height: usize,
    bits_per_pixel: u8,
    format: Format,
    plane_order: []const u16,
) Error!Packed {
    if (width == 0 or height == 0) return error.InvalidDimensions;
    if (width % tile_width != 0 or height % tile_height != 0) return error.InvalidDimensions;
    if (indices.len != width * height) return error.InvalidDimensions;

    const tiles_x = width / tile_width;
    const tiles_y = height / tile_height;
    const tile_count = tiles_x * tiles_y;

    const bytes_per_tile: usize = switch (format) {
        .chunky => try bytesPerChunkyTile(bits_per_pixel),
        .planar => tile_width * tile_height * bits_per_pixel / 8,
    };

    const bytes = try allocator.alloc(u8, tile_count * bytes_per_tile);
    errdefer allocator.free(bytes);
    @memset(bytes, 0);

    var tile_y: usize = 0;
    while (tile_y < tiles_y) : (tile_y += 1) {
        var tile_x: usize = 0;
        while (tile_x < tiles_x) : (tile_x += 1) {
            const tile_index = tile_y * tiles_x + tile_x;
            const tile_out = bytes[tile_index * bytes_per_tile ..][0..bytes_per_tile];

            switch (format) {
                .chunky => try packChunky(tile_out, indices, width, tile_x, tile_y, bits_per_pixel),
                .planar => try packPlanar(tile_out, indices, width, tile_x, tile_y, bits_per_pixel, plane_order),
            }
        }
    }

    return .{ .bytes = bytes, .tile_count = @intCast(tile_count) };
}

fn pixelAt(indices: []const u8, width: usize, x: usize, y: usize) u8 {
    return indices[y * width + x];
}

fn packChunky(
    out: []u8,
    indices: []const u8,
    width: usize,
    tile_x: usize,
    tile_y: usize,
    bits_per_pixel: u8,
) Error!void {
    switch (bits_per_pixel) {
        8 => {
            for (0..tile_height) |row| {
                for (0..tile_width) |column| {
                    out[row * tile_width + column] =
                        pixelAt(indices, width, tile_x * tile_width + column, tile_y * tile_height + row);
                }
            }
        },
        4 => {
            // Dois pixels por byte; o da esquerda ocupa o nibble alto.
            for (0..tile_height) |row| {
                for (0..tile_width / 2) |pair| {
                    const left = pixelAt(indices, width, tile_x * tile_width + pair * 2, tile_y * tile_height + row);
                    const right = pixelAt(indices, width, tile_x * tile_width + pair * 2 + 1, tile_y * tile_height + row);
                    out[row * (tile_width / 2) + pair] = (left << 4) | (right & 0x0F);
                }
            }
        },
        else => return error.UnsupportedBitsPerPixel,
    }
}

fn packPlanar(
    out: []u8,
    indices: []const u8,
    width: usize,
    tile_x: usize,
    tile_y: usize,
    bits_per_pixel: u8,
    plane_order: []const u16,
) Error!void {
    if (plane_order.len != 0 and plane_order.len != bits_per_pixel) return error.InvalidPlaneOrder;

    var plane_index: usize = 0;
    while (plane_index < bits_per_pixel) : (plane_index += 1) {
        // `plane_order` reordena os planos de SAIDA; sem ordem declarada, identidade.
        const source_plane: u3 = if (plane_order.len == 0)
            @intCast(plane_index)
        else blk: {
            const value = plane_order[plane_index];
            if (value >= bits_per_pixel) return error.InvalidPlaneOrder;
            break :blk @intCast(value);
        };

        var row: usize = 0;
        while (row < tile_height) : (row += 1) {
            var bits: u8 = 0;
            var column: usize = 0;
            while (column < tile_width) : (column += 1) {
                const pixel = pixelAt(indices, width, tile_x * tile_width + column, tile_y * tile_height + row);
                const bit: u8 = (pixel >> source_plane) & 0x01;
                // Bit mais significativo = pixel mais a esquerda (convencao NES/Genesis).
                bits |= bit << @intCast(7 - column);
            }
            out[plane_index * tile_height + row] = bits;
        }
    }
}

// ---------------------------------------------------------------------------
// Testes
// ---------------------------------------------------------------------------

test "chunky 4bpp: dois pixels por byte, esquerda no nibble alto" {
    const allocator = std.testing.allocator;
    var indices: [64]u8 = @splat(0);
    indices[0] = 0x0A; // pixel (0,0)
    indices[1] = 0x03; // pixel (1,0)

    const result = try pack(allocator, &indices, 8, 8, 4, .chunky, &.{});
    defer allocator.free(result.bytes);

    try std.testing.expectEqual(@as(usize, 32), result.bytes.len);
    try std.testing.expectEqual(@as(u8, 0xA3), result.bytes[0]);
    try std.testing.expectEqual(@as(u32, 1), result.tile_count);
}

test "planar 4bpp: um bit por plano, MSB a esquerda" {
    const allocator = std.testing.allocator;
    var indices: [64]u8 = @splat(0);
    // linha 0: apenas o pixel 0 tem valor 0b0001 (so plano 0)
    indices[0] = 0x01;
    // linha 1: apenas o pixel 7 tem valor 0b1000 (so plano 3)
    indices[8 + 7] = 0x08;

    const result = try pack(allocator, &indices, 8, 8, 4, .planar, &.{});
    defer allocator.free(result.bytes);

    try std.testing.expectEqual(@as(usize, 32), result.bytes.len);
    // plano 0, linha 0: bit 7 ligado
    try std.testing.expectEqual(@as(u8, 0x80), result.bytes[0 * 8 + 0]);
    // plano 0, linha 1: nada
    try std.testing.expectEqual(@as(u8, 0x00), result.bytes[0 * 8 + 1]);
    // plano 3, linha 1: bit 0 ligado
    try std.testing.expectEqual(@as(u8, 0x01), result.bytes[3 * 8 + 1]);
}

test "planar respeita plane_order" {
    const allocator = std.testing.allocator;
    var indices: [64]u8 = @splat(0);
    indices[0] = 0x01; // so plano 0

    const identity = try pack(allocator, &indices, 8, 8, 4, .planar, &.{});
    defer allocator.free(identity.bytes);
    const reversed = try pack(allocator, &indices, 8, 8, 4, .planar, &.{ 3, 2, 1, 0 });
    defer allocator.free(reversed.bytes);

    // Com ordem invertida, o plano 0 do pixel cai no ultimo bloco de saida.
    try std.testing.expectEqual(@as(u8, 0x80), identity.bytes[0]);
    try std.testing.expectEqual(@as(u8, 0x80), reversed.bytes[3 * 8]);
    try std.testing.expectEqual(@as(u8, 0x00), reversed.bytes[0]);
}

test "multi-tile: 16x8 gera dois tiles em ordem de leitura" {
    const allocator = std.testing.allocator;
    var indices: [16 * 8]u8 = @splat(0);
    indices[0] = 0x05; // tile 0
    indices[8] = 0x05; // tile 1, pixel (0,0) local

    const result = try pack(allocator, &indices, 16, 8, 4, .chunky, &.{});
    defer allocator.free(result.bytes);

    try std.testing.expectEqual(@as(u32, 2), result.tile_count);
    try std.testing.expectEqual(@as(usize, 64), result.bytes.len);
    try std.testing.expectEqual(@as(u8, 0x50), result.bytes[0]);
    try std.testing.expectEqual(@as(u8, 0x50), result.bytes[32]);
}

test "dimensao que nao e multipla de 8 e erro" {
    const allocator = std.testing.allocator;
    var indices: [63]u8 = @splat(0);
    try std.testing.expectError(error.InvalidDimensions, pack(allocator, &indices, 7, 9, 4, .chunky, &.{}));
}

test "plane_order invalido e erro" {
    const allocator = std.testing.allocator;
    var indices: [64]u8 = @splat(0);
    try std.testing.expectError(
        error.InvalidPlaneOrder,
        pack(allocator, &indices, 8, 8, 4, .planar, &.{ 0, 1 }),
    );
}
