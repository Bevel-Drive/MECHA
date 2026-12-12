// SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0
//! MECHA — formato `.mts` (MECHA Tile Set): paleta + tiles empacotados.
//!
//! Este arquivo e INTERMEDIARIO de build: o pipeline o produz, a RAL de cada alvo o
//! consome no build. Nada e lido em runtime pelo jogo (S4, contrato §7).
//!
//! Layout (little-endian, 24 bytes de header):
//!
//! ```text
//! 0  4  magic "MTS1"
//! 4  1  version
//! 5  1  tile_format  (0 planar, 1 chunky)
//! 6  1  bits_per_pixel
//! 7  1  plane_count
//! 8  1  tile_width
//! 9  1  tile_height
//! 10 2  palette_entries
//! 12 4  tile_count
//! 16 4  payload_bytes
//! 20 4  checksum (soma de paleta + payload, mod 2^32)
//! 24 .. paleta: palette_entries * 3 bytes RGB
//! ..    payload
//! ```
const std = @import("std");
const png = @import("png.zig");

pub const magic = [_]u8{ 'M', 'T', 'S', '1' };
pub const version: u8 = 1;
pub const header_bytes: usize = 24;

pub const TileFormat = enum(u8) { planar = 0, chunky = 1 };

pub const Asset = struct {
    tile_format: TileFormat,
    bits_per_pixel: u8,
    plane_count: u8,
    tile_width: u8,
    tile_height: u8,
    tile_count: u32,
    palette: []const png.Rgb,
    payload: []const u8,
};

pub const Error = error{
    NotAnAsset,
    Truncated,
    BadVersion,
    BadChecksum,
    InvalidField,
    OutOfMemory,
};

pub fn checksum(palette: []const png.Rgb, payload: []const u8) u32 {
    var sum: u32 = 0;
    for (palette) |color| {
        sum +%= color.r;
        sum +%= color.g;
        sum +%= color.b;
    }
    for (payload) |byte| sum +%= byte;
    return sum;
}

pub fn write(allocator: std.mem.Allocator, asset: Asset) Error![]u8 {
    if (asset.palette.len > 256) return error.InvalidField;

    const total = header_bytes + asset.palette.len * 3 + asset.payload.len;
    const bytes = try allocator.alloc(u8, total);
    errdefer allocator.free(bytes);
    @memset(bytes, 0);

    @memcpy(bytes[0..4], &magic);
    bytes[4] = version;
    bytes[5] = @intFromEnum(asset.tile_format);
    bytes[6] = asset.bits_per_pixel;
    bytes[7] = asset.plane_count;
    bytes[8] = asset.tile_width;
    bytes[9] = asset.tile_height;
    std.mem.writeInt(u16, bytes[10..12], @intCast(asset.palette.len), .little);
    std.mem.writeInt(u32, bytes[12..16], asset.tile_count, .little);
    std.mem.writeInt(u32, bytes[16..20], @intCast(asset.payload.len), .little);
    std.mem.writeInt(u32, bytes[20..24], checksum(asset.palette, asset.payload), .little);

    var offset = header_bytes;
    for (asset.palette) |color| {
        bytes[offset + 0] = color.r;
        bytes[offset + 1] = color.g;
        bytes[offset + 2] = color.b;
        offset += 3;
    }
    @memcpy(bytes[offset..][0..asset.payload.len], asset.payload);

    return bytes;
}

pub fn parse(allocator: std.mem.Allocator, bytes: []const u8) Error!Asset {
    if (bytes.len < header_bytes) return error.Truncated;
    if (!std.mem.eql(u8, bytes[0..4], &magic)) return error.NotAnAsset;
    if (bytes[4] != version) return error.BadVersion;

    const tile_format = switch (bytes[5]) {
        0 => TileFormat.planar,
        1 => TileFormat.chunky,
        else => return error.InvalidField,
    };
    const bits_per_pixel = bytes[6];
    const plane_count = bytes[7];
    const tile_width = bytes[8];
    const tile_height = bytes[9];
    const palette_entries = std.mem.readInt(u16, bytes[10..12], .little);
    const tile_count = std.mem.readInt(u32, bytes[12..16], .little);
    const payload_bytes = std.mem.readInt(u32, bytes[16..20], .little);
    const stored_checksum = std.mem.readInt(u32, bytes[20..24], .little);

    if (palette_entries > 256) return error.InvalidField;
    const palette_offset = header_bytes;
    const payload_offset = palette_offset + @as(usize, palette_entries) * 3;
    if (payload_offset + payload_bytes > bytes.len) return error.Truncated;

    const palette = try allocator.alloc(png.Rgb, palette_entries);
    errdefer allocator.free(palette);
    for (palette, 0..) |*color, index| {
        const base = palette_offset + index * 3;
        color.* = .{ .r = bytes[base], .g = bytes[base + 1], .b = bytes[base + 2] };
    }

    const payload = bytes[payload_offset..][0..payload_bytes];
    if (checksum(palette, payload) != stored_checksum) return error.BadChecksum;

    return .{
        .tile_format = tile_format,
        .bits_per_pixel = bits_per_pixel,
        .plane_count = plane_count,
        .tile_width = tile_width,
        .tile_height = tile_height,
        .tile_count = tile_count,
        .palette = palette,
        .payload = payload,
    };
}

// ---------------------------------------------------------------------------
// Testes
// ---------------------------------------------------------------------------

const testing = std.testing;

const sample = Asset{
    .tile_format = .planar,
    .bits_per_pixel = 4,
    .plane_count = 4,
    .tile_width = 8,
    .tile_height = 8,
    .tile_count = 1,
    .palette = &.{ .{ .r = 1, .g = 2, .b = 3 }, .{ .r = 4, .g = 5, .b = 6 } },
    .payload = &.{ 0xAA, 0xBB, 0xCC },
};

test "escrita e leitura preservam todos os campos" {
    const bytes = try write(testing.allocator, sample);
    defer testing.allocator.free(bytes);

    const parsed = try parse(testing.allocator, bytes);
    defer testing.allocator.free(parsed.palette);

    try testing.expectEqual(TileFormat.planar, parsed.tile_format);
    try testing.expectEqual(@as(u8, 4), parsed.bits_per_pixel);
    try testing.expectEqual(@as(u32, 1), parsed.tile_count);
    try testing.expectEqual(@as(usize, 2), parsed.palette.len);
    try testing.expectEqual(@as(u8, 6), parsed.palette[1].b);
    try testing.expectEqualSlices(u8, sample.payload, parsed.payload);
}

test "checksum adulterado e recusado" {
    const bytes = try write(testing.allocator, sample);
    defer testing.allocator.free(bytes);

    bytes[header_bytes + 2 * 3 + 1] ^= 0xFF; // muda um byte do payload (apos a paleta)
    try testing.expectError(error.BadChecksum, parse(testing.allocator, bytes));
}

test "magic errado e recusado" {
    var bytes: [header_bytes]u8 = @splat(0);
    bytes[0] = 'X';
    try testing.expectError(error.NotAnAsset, parse(testing.allocator, &bytes));
}

test "arquivo truncado e recusado" {
    try testing.expectError(error.Truncated, parse(testing.allocator, &[_]u8{ 'M', 'T', 'S', '1', 1 }));
}
