// SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0
//! MECHA — gerador de `mecha_caps.h`.
//!
//! Norma: docs/specs/abi-spec.md §2, docs/specs/gds-spec.md §3.2-3.8,
//!        docs/adr/0006-capability-fail-fast.md
//!
//! Tudo que sai daqui e DERIVADO de `.ads`/`.gds`. Nenhum numero de hardware e escrito
//! a mao: se faltar dado, o gerador reporta com o caminho do campo e nao escreve nada.
//!
//! O header e DADO, nao codigo: nenhum `#ifdef` de plataforma. As unicas condicionais
//! permitidas no codigo portatil sao as macros `MECHA_HAS_*` geradas aqui.
const std = @import("std");
const model = @import("../model.zig");
const capabilities = @import("../capabilities.zig");
const abi_facts = @import("../abi_facts.zig");

pub const Error = error{ OutOfMemory, WriteFailed };

/// Valores estaveis de `pipeline_model`. NUNCA reordene: estao no contrato publico.
const pipeline_values = [_]u8{ 0, 1, 2, 3 };
const pipeline_tags = [_][]const u8{
    "tile_sprite_scanline",
    "framebuffer_chunky",
    "rasterizer_fixed",
    "rasterizer_programmable",
};

/// `runtime.vblank_irq` → `RUNTIME_VBLANK_IRQ`, para montar `MECHA_HAS_<...>`.
fn upperSnake(text: []const u8, buffer: []u8) []const u8 {
    const length = @min(text.len, buffer.len);
    for (text[0..length], 0..) |byte, index| {
        buffer[index] = switch (byte) {
            '.' => '_',
            'a'...'z' => byte - ('a' - 'A'),
            else => byte,
        };
    }
    return buffer[0..length];
}

fn mainCpu(ads: *const model.Ads) ?*const model.Cpu {
    for (ads.cpu) |*cpu| {
        if (cpu.role == .main) return cpu;
    }
    return null;
}

fn largestRegionBytes(ads: *const model.Ads) u64 {
    var largest: u64 = 0;
    for (ads.memory.regions) |region| {
        if (region.size > largest) largest = region.size;
    }
    return largest;
}

fn largestRegionOfKind(ads: *const model.Ads, kind: model.RegionKind) u64 {
    var largest: u64 = 0;
    for (ads.memory.regions) |region| {
        if (region.kind == kind and region.size > largest) largest = region.size;
    }
    return largest;
}

/// `mecha_size_t` indexa a maior regiao declarada (MSL R4).
fn sizeTBits(largest: u64) u8 {
    if (largest <= 0xFFFF) return 16;
    if (largest <= 0xFFFF_FFFF) return 32;
    return 64;
}

/// `address_bus_bits` arredondado para 16/32/64 (abi-spec §2).
fn ptrBits(address_bus_bits: u8) u16 {
    if (address_bus_bits <= 16) return 16;
    if (address_bus_bits <= 32) return 32;
    return 64;
}

fn refreshX100(hertz: f64) u32 {
    const scaled = hertz * 100.0;
    if (!(scaled > 0.0)) return 0;
    return @intFromFloat(@round(scaled));
}

fn gdsHasEffect(gds: *const model.Gds, name: []const u8) bool {
    for (gds.effects) |effect| {
        if (std.mem.eql(u8, @tagName(effect), name)) return true;
    }
    return false;
}

fn ralProvides(ads: *const model.Ads, capability_id: []const u8) bool {
    if (ads.ral) |ral| {
        for (ral.provides_capabilities) |provided| {
            if (std.mem.eql(u8, provided, capability_id)) return true;
        }
    }
    return false;
}

/// Resolucao de capability booleana pela origem declarada (build-plan.md §3.2).
fn booleanCapability(ads: *const model.Ads, gds: *const model.Gds, id: []const u8) bool {
    if (std.mem.startsWith(u8, id, "video.")) {
        return gdsHasEffect(gds, id["video.".len..]);
    }
    if (std.mem.eql(u8, id, "runtime.deterministic_timing")) {
        const cpu = mainCpu(ads) orelse return false;
        return cpu.cycle_model == .exact;
    }
    return ralProvides(ads, id);
}

const CountMapping = struct {
    macro: []const u8,
    value: u64,
    /// `true` quando o valor e uma quantidade (bytes) e nao um limite `(n <= N)`.
    quantity: bool = false,
};

fn countMapping(ads: *const model.Ads, gds: *const model.Gds, id: []const u8) ?CountMapping {
    const palette: u64 = if (gds.color.palette) |p| p.entries else 0;
    const per_line: u64 = if (gds.sprites) |s| s.max_per_scanline else 0;
    const per_frame: u64 = if (gds.sprites) |s| s.max_per_frame else 0;

    if (std.mem.eql(u8, id, "video.planes")) {
        return .{ .macro = "MECHA_HAS_VIDEO_TILE_PLANES", .value = gds.planes.len };
    }
    if (std.mem.eql(u8, id, "video.sprites_per_line")) {
        return .{ .macro = "MECHA_HAS_VIDEO_SPRITES_PER_LINE", .value = per_line };
    }
    if (std.mem.eql(u8, id, "video.sprites_per_frame")) {
        return .{ .macro = "MECHA_HAS_VIDEO_SPRITES_PER_FRAME", .value = per_frame };
    }
    if (std.mem.eql(u8, id, "video.palette_entries")) {
        return .{ .macro = "MECHA_HAS_VIDEO_PALETTE_ENTRIES", .value = palette };
    }
    if (std.mem.eql(u8, id, "storage.sram")) {
        return .{
            .macro = "MECHA_HAS_STORAGE_SRAM",
            .value = largestRegionOfKind(ads, .save_ram),
            .quantity = true,
        };
    }
    return null;
}

pub const Source = struct {
    ads_path: []const u8,
    gds_path: []const u8,
    caps_hash: []const u8,
};

/// Escreve o header completo. Em caso de dado faltando, reporta e retorna sem escrever
/// o restante (o chamador descarta o buffer).
pub fn generate(
    ads: *const model.Ads,
    gds: *const model.Gds,
    source: Source,
    writer: *std.Io.Writer,
    report: *model.Reporter,
) Error!void {
    const cpu = mainCpu(ads) orelse {
        report.add(source.ads_path, "cpu: nenhuma entrada com role `main`", .{});
        return;
    };
    const facts = abi_facts.forAbi(ads.toolchain.abi) orelse {
        report.add(source.ads_path, "toolchain.abi: \"{s}\" sem fatos em src/build/abi_facts.zig",
            .{ads.toolchain.abi});
        return;
    };

    const largest = largestRegionBytes(ads);
    const size_bits = sizeTBits(largest);
    const ptr_bits = ptrBits(cpu.address_bus_bits);
    const has_heap = if (ads.memory.heap) |heap| heap.policy != .none else false;
    const palette_entries: u64 = if (gds.color.palette) |p| p.entries else 0;
    const per_line: u64 = if (gds.sprites) |s| s.max_per_scanline else 0;
    const per_frame: u64 = if (gds.sprites) |s| s.max_per_frame else 0;

    try writer.writeAll(
        \\/* SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0 */
        \\/* MECHA — mecha_caps.h GERADO. NAO EDITE.
        \\ *
        \\ * Gerador:   src/build/emit/caps.zig
        \\
    );
    try writer.print(" * Alvo:      {s}\n", .{ads.id});
    try writer.print(" * Entrada:   {s}\n", .{source.ads_path});
    try writer.print(" *            {s}\n", .{source.gds_path});
    try writer.print(" * caps_hash: {s}\n", .{source.caps_hash});
    try writer.writeAll(
        \\ *
        \\ * Fonte de verdade: o par .ads/.gds e src/build/model.zig. Se este arquivo estiver
        \\ * errado, o bug esta no gerador — nunca aqui (AGENTS.md §11).
        \\ */
        \\#ifndef MECHA_CAPS_H
        \\#define MECHA_CAPS_H
        \\
        \\
        \\/* --- Identidade --- */
        \\
    );
    try writer.print("#define MECHA_TARGET_ID \"{s}\"\n", .{ads.id});
    try writer.print("#define MECHA_CAPS_HASH \"{s}\"\n\n", .{source.caps_hash});

    try writer.writeAll("/* --- ABI (docs/specs/abi-spec.md §2) --- */\n");
    try writer.writeAll(
        \\/* MSL R1: char de 8 bits e pre-requisito de alvo, nao uma derivacao. */
        \\
    );
    try writer.writeAll("#define MECHA_ABI_CHAR_BIT 8\n");
    try writer.print("#define MECHA_ABI_SIZE_T_BITS {d} /* maior regiao: 0x{X} bytes (MSL R4) */\n",
        .{ size_bits, largest });
    try writer.print("#define MECHA_ABI_PTR_BITS {d} /* address_bus_bits: {d} */\n",
        .{ ptr_bits, cpu.address_bus_bits });
    try writer.print("#define MECHA_ABI_MAX_ALIGN {d}\n", .{facts.max_align});
    try writer.print("#define MECHA_ABI_STACK_ALIGN {d}\n", .{facts.stack_align});
    try writer.print("#define MECHA_ABI_ENDIAN_LITTLE {d}\n",
        .{@intFromBool(cpu.endianness == .little)});
    try writer.print("#define MECHA_ABI_HAS_FPU_IEEE754 {d}\n",
        .{@intFromBool(cpu.has_fpu and cpu.ieee754)});
    try writer.print("#define MECHA_ABI_HAS_INT64 {d}\n", .{@intFromBool(facts.has_int64)});
    try writer.print("#define MECHA_ABI_HAS_HEAP {d}\n", .{@intFromBool(has_heap)});
    try writer.print("#define MECHA_ABI_FUNCTION_POINTER_IS_DATA_POINTER {d}\n",
        .{@intFromBool(facts.function_pointer_is_data_pointer)});
    try writer.print("#define MECHA_ABI_SUPPORTS_VARARGS {d}\n\n",
        .{@intFromBool(facts.supports_varargs)});

    try writer.writeAll("/* --- Pipeline grafico --- */\n");
    {
        var buffer: [64]u8 = undefined;
        for (pipeline_tags, pipeline_values) |tag, value| {
            const upper = upperSnake(tag, &buffer);
            try writer.print("#define MECHA_PIPELINE_{s} {d}\n", .{ upper, value });
        }
        const model_upper = upperSnake(@tagName(gds.video.pipeline_model), &buffer);
        try writer.print("#define MECHA_PIPELINE_MODEL MECHA_PIPELINE_{s}\n", .{model_upper});
        // Gate de header: mecha/tile.h so existe em alvo de tiles (ADR 0006).
        const has_tiles = gds.video.pipeline_model == .tile_sprite_scanline;
        try writer.print("#define MECHA_HAS_TILE_PIPELINE ({d})\n\n", .{@intFromBool(has_tiles)});
    }

    try writer.writeAll("/* --- Video --- */\n");
    try writer.print("#define MECHA_VIDEO_WIDTH_PX {d}\n", .{gds.video.base_resolution.width});
    try writer.print("#define MECHA_VIDEO_HEIGHT_PX {d}\n", .{gds.video.base_resolution.height});
    try writer.print("#define MECHA_VIDEO_SCANLINES {d}\n", .{gds.video.scanlines_per_frame});
    try writer.print("#define MECHA_VIDEO_REFRESH_HZ_X100 {d}\n", .{refreshX100(gds.video.refresh_hz)});
    try writer.print("#define MECHA_VIDEO_PALETTE_ENTRIES {d}\n", .{palette_entries});
    try writer.print("#define MECHA_VIDEO_SPRITES_PER_LINE {d}\n", .{per_line});
    try writer.print("#define MECHA_VIDEO_SPRITES_PER_FRAME {d}\n\n", .{per_frame});

    try writer.writeAll("/* --- Memoria --- */\n");
    try writer.print("#define MECHA_MEMORY_WORK_RAM_BYTES 0x{X}\n",
        .{largestRegionOfKind(ads, .work_ram)});
    try writer.print("#define MECHA_MEMORY_SAVE_RAM_BYTES 0x{X}\n\n",
        .{largestRegionOfKind(ads, .save_ram)});

    // Identificadores do .gds: o jogo usa nome, nunca indice magico.
    try writer.writeAll("/* --- Planos e slots de VRAM (do .gds) --- */\n");
    {
        var buffer: [64]u8 = undefined;
        for (gds.planes, 0..) |plane, index| {
            const upper = upperSnake(plane.id, &buffer);
            try writer.print("#define MECHA_PLANE_{s} {d}\n", .{ upper, index });
        }
        if (gds.vram) |vram| {
            for (vram.layout, 0..) |slot, index| {
                const upper = upperSnake(slot.id, &buffer);
                try writer.print("#define MECHA_VRAM_SLOT_{s} {d}\n", .{ upper, index });
            }
        }
    }
    try writer.writeAll("\n");

    try writer.writeAll("/* --- Capabilities (vocabulario fechado: src/build/capabilities.zig) --- */\n");
    for (capabilities.all) |capability| {
        switch (capability.kind) {
            .count => {
                const mapping = countMapping(ads, gds, capability.id) orelse {
                    report.add(source.gds_path,
                        "capability \"{s}\": contagem sem mapeamento no gerador de caps",
                        .{capability.id});
                    continue;
                };
                if (mapping.quantity) {
                    try writer.print("#define {s} (({d}) > 0)\n", .{ mapping.macro, mapping.value });
                } else {
                    try writer.print("#define {s}(n) ((n) <= {d})\n", .{ mapping.macro, mapping.value });
                }
            },
            .boolean, .enumeration => {
                var buffer: [64]u8 = undefined;
                const suffix = upperSnake(capability.id, &buffer);
                const present = booleanCapability(ads, gds, capability.id);
                try writer.print("#define MECHA_HAS_{s} ({d})\n",
                    .{ suffix, @intFromBool(present) });
            },
        }
    }

    try writer.writeAll(
        \\
        \\#endif /* MECHA_CAPS_H */
        \\
    );
}

// ---------------------------------------------------------------------------
// Testes
// ---------------------------------------------------------------------------

test "todo capability video.<efeito> corresponde a um tag do enum Effect" {
    // Guarda contra divergencia entre capabilities.zig e model.Effect: um id errado
    // produziria uma macro que nunca liga, sem erro em lugar nenhum.
    for (capabilities.all) |capability| {
        if (capability.kind != .boolean) continue;
        if (!std.mem.startsWith(u8, capability.id, "video.")) continue;
        const name = capability.id["video.".len..];

        var found = false;
        inline for (@typeInfo(model.Effect).@"enum".field_names) |tag| {
            if (std.mem.eql(u8, tag, name)) found = true;
        }
        if (!found) std.debug.print("capability sem efeito correspondente: {s}\n", .{capability.id});
        try std.testing.expect(found);
    }
}

test "upperSnake converte id em macro" {
    var buffer: [64]u8 = undefined;
    try std.testing.expectEqualStrings("RUNTIME_VBLANK_IRQ", upperSnake("runtime.vblank_irq", &buffer));
    try std.testing.expectEqualStrings("VIDEO_ALPHA_BLEND", upperSnake("video.alpha_blend", &buffer));
}

test "sizeTBits cobre a maior regiao" {
    try std.testing.expectEqual(@as(u8, 16), sizeTBits(0xFFFF));
    try std.testing.expectEqual(@as(u8, 32), sizeTBits(0x10000));
    try std.testing.expectEqual(@as(u8, 32), sizeTBits(0xFFFF_FFFF));
    try std.testing.expectEqual(@as(u8, 64), sizeTBits(0x1_0000_0000));
}

test "ptrBits arredonda o barramento de endereco" {
    try std.testing.expectEqual(@as(u16, 16), ptrBits(16));
    try std.testing.expectEqual(@as(u16, 32), ptrBits(24));
    try std.testing.expectEqual(@as(u16, 32), ptrBits(32));
    try std.testing.expectEqual(@as(u16, 64), ptrBits(48));
}

test "refreshX100 preserva a taxa real" {
    try std.testing.expectEqual(@as(u32, 5992), refreshX100(59.9227));
    try std.testing.expectEqual(@as(u32, 5973), refreshX100(59.7275));
    try std.testing.expectEqual(@as(u32, 6000), refreshX100(60.0));
}
