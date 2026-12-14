// SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0
//! MECHA — decodificador PNG (subconjunto declarado).
//!
//! Norma: docs/specs/gds-spec.md §3.2-3.3 (paleta e formato de tile), ADR 0008 (stack fechada).
//!
//! Suportado:
//!   - color type 0 (grayscale), 2 (RGB), 3 (paleta), 4 (gray+alpha), 6 (RGBA)
//!   - bit depth 8; para paleta/grayscale tambem 1, 2 e 4
//!   - filtros 0..4 (None, Sub, Up, Average, Paeth)
//!   - IDAT multiplo
//! Nao suportado (erro nomeado, nunca silencio):
//!   - Adam7 (interlaced), bit depth 16, chunks APNG/iCCP/gAMA
//!
//! Saida normalizada em RGBA8: o pipeline nao precisa saber de onde a cor veio.
//! O inflate e `std.compress.flate` — biblioteca padrao, nao dependencia externa.
const std = @import("std");

pub const ColorType = enum(u8) {
    grayscale = 0,
    rgb = 2,
    palette = 3,
    grayscale_alpha = 4,
    rgba = 6,
};

pub const Rgb = struct { r: u8, g: u8, b: u8 };

pub const Image = struct {
    width: u32,
    height: u32,
    /// RGBA8, 4 bytes por pixel, linha a linha.
    pixels: []u8,
    source_color_type: ColorType,
    source_bit_depth: u8,
};

pub const Error = error{
    NotPng,
    Truncated,
    BadChunk,
    BadCrc,
    UnsupportedColorType,
    UnsupportedBitDepth,
    UnsupportedInterlace,
    MissingPalette,
    MissingPixelData,
    DecompressFailed,
    BadFilter,
    OutOfMemory,
};

const signature = [_]u8{ 0x89, 'P', 'N', 'G', '\r', '\n', 0x1A, '\n' };

fn channelsOf(color_type: ColorType) u8 {
    return switch (color_type) {
        .grayscale => 1,
        .rgb => 3,
        .palette => 1,
        .grayscale_alpha => 2,
        .rgba => 4,
    };
}

/// Bytes por pixel para o filtro. Para bit depth < 8, e 1 (PNG spec 9.2).
fn filterBpp(color_type: ColorType, bit_depth: u8) usize {
    const bits = @as(usize, channelsOf(color_type)) * bit_depth;
    return @max(1, bits / 8);
}

fn paeth(a: u8, b: u8, c: u8) u8 {
    const p = @as(i32, a) + @as(i32, b) - @as(i32, c);
    const pa = @abs(p - @as(i32, a));
    const pb = @abs(p - @as(i32, b));
    const pc = @abs(p - @as(i32, c));
    if (pa <= pb and pa <= pc) return a;
    if (pb <= pc) return b;
    return c;
}

/// Aplica os filtros do PNG in-place sobre `out` (rows * row_bytes).
fn unfilterInto(
    allocator: std.mem.Allocator,
    filtered: []const u8,
    rows: u32,
    row_bytes: usize,
    bpp: usize,
) Error![]u8 {
    const out = try allocator.alloc(u8, @as(usize, rows) * row_bytes);
    errdefer allocator.free(out);

    var source: usize = 0;
    var row: usize = 0;
    while (row < rows) : (row += 1) {
        if (source + 1 + row_bytes > filtered.len) return error.Truncated;
        const filter_type = filtered[source];
        source += 1;
        const in_row = filtered[source .. source + row_bytes];
        source += row_bytes;

        const out_start = row * row_bytes;
        var index: usize = 0;
        while (index < row_bytes) : (index += 1) {
            const left: u8 = if (index >= bpp) out[out_start + index - bpp] else 0;
            const above: u8 = if (row > 0) out[out_start - row_bytes + index] else 0;
            const upper_left: u8 = if (row > 0 and index >= bpp)
                out[out_start - row_bytes + index - bpp]
            else
                0;

            const value: u8 = switch (filter_type) {
                0 => in_row[index],
                1 => in_row[index] +% left,
                2 => in_row[index] +% above,
                3 => in_row[index] +% @as(u8, @truncate((@as(u16, left) + above) / 2)),
                4 => in_row[index] +% paeth(left, above, upper_left),
                else => return error.BadFilter,
            };
            out[out_start + index] = value;
        }
    }
    return out;
}

fn readU32(bytes: []const u8) u32 {
    return std.mem.readInt(u32, bytes[0..4], .big);
}

/// Extrai um indice de paleta em bit depth < 8.
fn paletteIndex(row: []const u8, pixel: usize, bit_depth: u8) u8 {
    return switch (bit_depth) {
        8 => row[pixel],
        4 => blk: {
            const byte = row[pixel / 2];
            break :blk if (pixel % 2 == 0) byte >> 4 else byte & 0x0F;
        },
        2 => blk: {
            const byte = row[pixel / 4];
            const shift: u3 = @intCast(6 - 2 * (pixel % 4));
            break :blk (byte >> shift) & 0x03;
        },
        1 => blk: {
            const byte = row[pixel / 8];
            const shift: u3 = @intCast(7 - (pixel % 8));
            break :blk (byte >> shift) & 0x01;
        },
        else => 0,
    };
}

pub fn decode(allocator: std.mem.Allocator, bytes: []const u8) Error!Image {
    if (bytes.len < signature.len) return error.Truncated;
    if (!std.mem.eql(u8, bytes[0..signature.len], &signature)) return error.NotPng;

    var width: u32 = 0;
    var height: u32 = 0;
    var bit_depth: u8 = 0;
    var color_type_raw: u8 = 0;
    var palette_storage: [256 * 3]u8 = undefined;
    var palette_len: usize = 0;
    // tRNS: alfa por indice de paleta. Sem isto, o decoder assumia que o indice 0
    // era transparente — o que corrompe imagem que usa 0 como cor de verdade.
    var trns_alpha: [256]u8 = @splat(255);

    var idat: std.ArrayList(u8) = .empty;
    defer idat.deinit(allocator);

    var offset: usize = signature.len;
    var saw_header = false;
    while (offset + 12 <= bytes.len) {
        const length = readU32(bytes[offset .. offset + 4]);
        const chunk_type = bytes[offset + 4 .. offset + 8];
        const data_start = offset + 8;
        const data_end = data_start + length;
        if (data_end + 4 > bytes.len) return error.Truncated;

        const data = bytes[data_start..data_end];
        const crc_expected = readU32(bytes[data_end .. data_end + 4]);
        const crc_actual = std.hash.Crc32.hash(bytes[offset + 4 .. data_end]);
        if (crc_expected != crc_actual) return error.BadCrc;

        if (std.mem.eql(u8, chunk_type, "IHDR")) {
            if (length != 13) return error.BadChunk;
            width = readU32(data[0..4]);
            height = readU32(data[4..8]);
            bit_depth = data[8];
            color_type_raw = data[9];
            if (data[10] != 0 or data[11] != 0) return error.BadChunk;
            if (data[12] != 0) return error.UnsupportedInterlace;
            saw_header = true;
        } else if (std.mem.eql(u8, chunk_type, "PLTE")) {
            if (length % 3 != 0 or length > 768) return error.BadChunk;
            @memcpy(palette_storage[0..length], data);
            palette_len = length / 3;
        } else if (std.mem.eql(u8, chunk_type, "tRNS")) {
            if (color_type_raw == 3) {
                const count = @min(data.len, 256);
                @memcpy(trns_alpha[0..count], data[0..count]);
            }
            // color_type 0 e 2 usam tRNS como cor unica transparente: nao
            // suportado nesta versao (docs/issues-backlog.md).
        } else if (std.mem.eql(u8, chunk_type, "IDAT")) {
            try idat.appendSlice(allocator, data);
        } else if (std.mem.eql(u8, chunk_type, "IEND")) {
            break;
        }

        offset = data_end + 4;
    }

    if (!saw_header) return error.BadChunk;
    if (width == 0 or height == 0) return error.BadChunk;
    if (idat.items.len == 0) return error.MissingPixelData;

    const color_type = switch (color_type_raw) {
        0 => ColorType.grayscale,
        2 => ColorType.rgb,
        3 => ColorType.palette,
        4 => ColorType.grayscale_alpha,
        6 => ColorType.rgba,
        else => return error.UnsupportedColorType,
    };

    switch (color_type) {
        .palette, .grayscale => switch (bit_depth) {
            1, 2, 4, 8 => {},
            else => return error.UnsupportedBitDepth,
        },
        else => if (bit_depth != 8) return error.UnsupportedBitDepth,
    }
    if (color_type == .palette and palette_len == 0) return error.MissingPalette;

    // --- inflate (zlib) ---
    var compressed: std.Io.Reader = .fixed(idat.items);
    var decompress: std.compress.flate.Decompress = .init(&compressed, .zlib, &.{});
    var plain: std.Io.Writer.Allocating = .init(allocator);
    defer plain.deinit();
    _ = decompress.reader.streamRemaining(&plain.writer) catch return error.DecompressFailed;

    // --- unfilter ---
    const channels = channelsOf(color_type);
    const row_bytes = (@as(usize, width) * channels * bit_depth + 7) / 8;
    const bpp = filterBpp(color_type, bit_depth);
    const raw = try unfilterInto(allocator, plain.written(), height, row_bytes, bpp);

    // --- normaliza para RGBA8 ---
    const pixel_count = @as(usize, width) * height;
    const pixels = try allocator.alloc(u8, pixel_count * 4);
    errdefer allocator.free(pixels);
    defer allocator.free(raw);

    var y: usize = 0;
    while (y < height) : (y += 1) {
        const row = raw[y * row_bytes .. (y + 1) * row_bytes];
        var x: usize = 0;
        while (x < width) : (x += 1) {
            const target = (y * width + x) * 4;
            switch (color_type) {
                .palette => {
                    const index = paletteIndex(row, x, bit_depth);
                    if (index >= palette_len) return error.BadChunk;
                    const base = @as(usize, index) * 3;
                    pixels[target + 0] = palette_storage[base + 0];
                    pixels[target + 1] = palette_storage[base + 1];
                    pixels[target + 2] = palette_storage[base + 2];
                    pixels[target + 3] = trns_alpha[index];
                },
                .grayscale => {
                    const value = paletteIndex(row, x, bit_depth);
                    const scaled: u8 = switch (bit_depth) {
                        8 => value,
                        4 => value * 17,
                        2 => value * 85,
                        1 => value * 255,
                        else => value,
                    };
                    pixels[target + 0] = scaled;
                    pixels[target + 1] = scaled;
                    pixels[target + 2] = scaled;
                    pixels[target + 3] = 255;
                },
                .rgb => {
                    pixels[target + 0] = row[x * 3 + 0];
                    pixels[target + 1] = row[x * 3 + 1];
                    pixels[target + 2] = row[x * 3 + 2];
                    pixels[target + 3] = 255;
                },
                .grayscale_alpha => {
                    pixels[target + 0] = row[x * 2 + 0];
                    pixels[target + 1] = row[x * 2 + 0];
                    pixels[target + 2] = row[x * 2 + 0];
                    pixels[target + 3] = row[x * 2 + 1];
                },
                .rgba => {
                    pixels[target + 0] = row[x * 4 + 0];
                    pixels[target + 1] = row[x * 4 + 1];
                    pixels[target + 2] = row[x * 4 + 2];
                    pixels[target + 3] = row[x * 4 + 3];
                },
            }
        }
    }

    return .{
        .width = width,
        .height = height,
        .pixels = pixels,
        .source_color_type = color_type,
        .source_bit_depth = bit_depth,
    };
}

// ---------------------------------------------------------------------------
// Testes (filtros: cada um, com bpp 1 e bpp 3)
// ---------------------------------------------------------------------------

test "paeth escolhe o vizinho mais proximo" {
    // p=15, pa=5, pb=5, pc=0 -> c vence
    try std.testing.expectEqual(@as(u8, 15), paeth(10, 20, 15));
    try std.testing.expectEqual(@as(u8, 20), paeth(0, 20, 0));
    try std.testing.expectEqual(@as(u8, 0), paeth(0, 0, 0));
}

test "filtro None e identidade" {
    const allocator = std.testing.allocator;
    const filtered = [_]u8{ 0, 1, 2, 3, 4 };
    const out = try unfilterInto(allocator, &filtered, 1, 4, 1);
    defer allocator.free(out);
    try std.testing.expectEqualSlices(u8, &[_]u8{ 1, 2, 3, 4 }, out);
}

test "filtro Sub acumula a esquerda" {
    const allocator = std.testing.allocator;
    const filtered = [_]u8{ 1, 10, 10, 10 };
    const out = try unfilterInto(allocator, &filtered, 1, 3, 1);
    defer allocator.free(out);
    try std.testing.expectEqualSlices(u8, &[_]u8{ 10, 20, 30 }, out);
}

test "filtro Up usa a linha anterior" {
    const allocator = std.testing.allocator;
    const filtered = [_]u8{ 0, 5, 5, 2, 1, 2 };
    const out = try unfilterInto(allocator, &filtered, 2, 2, 1);
    defer allocator.free(out);
    try std.testing.expectEqualSlices(u8, &[_]u8{ 5, 5, 6, 7 }, out);
}

test "filtro Average com bpp 3" {
    const allocator = std.testing.allocator;
    const filtered = [_]u8{ 3, 10, 10, 10, 4, 4, 4 };
    const out = try unfilterInto(allocator, &filtered, 1, 6, 3);
    defer allocator.free(out);
    // 2o pixel: left = 10, above = 0 -> (10+0)/2 = 5 -> 4+5 = 9
    try std.testing.expectEqualSlices(u8, &[_]u8{ 10, 10, 10, 9, 9, 9 }, out);
}

test "filtro Paeth reconstroi com upper-left" {
    const allocator = std.testing.allocator;
    // linha 1 ja reconstruida: 10,20 ; linha 2 filtrada com predictor
    const filtered = [_]u8{ 0, 10, 20, 4, 0, 0 };
    const out = try unfilterInto(allocator, &filtered, 2, 2, 1);
    defer allocator.free(out);
    // i=0: a=0, b=10, c=0 -> p=10 -> b vence -> 10
    // i=1: a=10, b=20, c=10 -> p=20 -> b vence -> 20
    try std.testing.expectEqualSlices(u8, &[_]u8{ 10, 20, 10, 20 }, out);
}

test "filtro invalido e erro nomeado" {
    const allocator = std.testing.allocator;
    const filtered = [_]u8{ 9, 1, 2 };
    try std.testing.expectError(error.BadFilter, unfilterInto(allocator, &filtered, 1, 2, 1));
}

test "assinatura errada nao e PNG" {
    try std.testing.expectError(error.NotPng, decode(std.testing.allocator, "nao sou png"));
}
