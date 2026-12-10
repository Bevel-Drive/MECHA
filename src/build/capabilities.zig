// SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0
//! MECHA — vocabulario FECHADO de capabilities.
//!
//! Norma: docs/adr/0006-capability-fail-fast.md
//! Consumido por: model.zig (validacao), generator (mecha_caps.h), conformidade.
//!
//! Adicionar uma capability exige, no MESMO PR:
//!   1. entrada nesta lista com `test` preenchido;
//!   2. teste de conformidade com o mesmo id em tests/conformance/<alvo>/;
//!   3. ADR se o dominio for novo.
const std = @import("std");

pub const Domain = enum { video, audio, input, runtime, storage, math, host };

pub const Kind = enum { boolean, count, enumeration };

pub const Capability = struct {
    id: []const u8,
    kind: Kind,
    unit: []const u8 = "",
    /// Campo do .ads/.gds que declara a capability.
    declared_in: []const u8,
    /// ID estavel do teste de conformidade que a prova.
    conformance_test: []const u8,
    notes: []const u8 = "",
};

pub const all = [_]Capability{
    .{ .id = "video.planes", .kind = .count, .unit = "layers", .declared_in = "planes[].length", .conformance_test = "gds_planes_count_matches_declaration" },
    .{ .id = "video.sprites_per_line", .kind = .count, .unit = "sprites", .declared_in = "sprites.max_per_scanline", .conformance_test = "gds_sprite_max_per_scanline_is_exact", .notes = "A capability mais importante de alvos de 8/16 bits." },
    .{ .id = "video.sprites_per_frame", .kind = .count, .unit = "sprites", .declared_in = "sprites.max_per_frame", .conformance_test = "gds_sprite_max_per_frame_is_exact" },
    .{ .id = "video.palette_entries", .kind = .count, .unit = "entries", .declared_in = "color.palette.entries", .conformance_test = "gds_palette_entries_are_addressable" },
    // Efeitos: o id da capability e SEMPRE `video.` + o tag do enum `model.Effect`.
    // O gerador de caps usa `@tagName(effect)` para casar; divergencia aqui vira
    // macro que nunca liga. Ordem = ordem do enum, para o header ser deterministico.
    .{ .id = "video.hscroll_per_scanline", .kind = .boolean, .declared_in = "effects[]", .conformance_test = "gds_effect_hscroll_per_scanline_observed" },
    .{ .id = "video.vscroll_per_scanline", .kind = .boolean, .declared_in = "effects[]", .conformance_test = "gds_effect_vscroll_per_scanline_observed" },
    .{ .id = "video.window", .kind = .boolean, .declared_in = "effects[]", .conformance_test = "gds_effect_window_observed" },
    .{ .id = "video.shadow_highlight", .kind = .boolean, .declared_in = "effects[]", .conformance_test = "gds_effect_shadow_highlight_observed" },
    .{ .id = "video.priority_blend", .kind = .boolean, .declared_in = "effects[]", .conformance_test = "gds_effect_priority_blend_observed" },
    .{ .id = "video.interlace", .kind = .boolean, .declared_in = "effects[]", .conformance_test = "gds_effect_interlace_observed" },
    .{ .id = "video.mosaic", .kind = .boolean, .declared_in = "effects[]", .conformance_test = "gds_effect_mosaic_observed" },
    .{ .id = "video.color_math_add", .kind = .boolean, .declared_in = "effects[]", .conformance_test = "gds_effect_color_math_add_observed" },
    .{ .id = "video.color_math_sub", .kind = .boolean, .declared_in = "effects[]", .conformance_test = "gds_effect_color_math_sub_observed" },
    .{ .id = "video.rotation_scaling", .kind = .boolean, .declared_in = "effects[]", .conformance_test = "gds_effect_rotation_scaling_observed" },
    .{ .id = "video.alpha_blend", .kind = .boolean, .declared_in = "effects[]", .conformance_test = "gds_effect_alpha_blend_observed", .notes = "Ausente no Genesis. Ver prompts/calibration/C-001." },
    .{ .id = "video.perspective_correction", .kind = .boolean, .declared_in = "effects[]", .conformance_test = "gds_effect_perspective_correction_observed" },
    .{ .id = "video.fog", .kind = .boolean, .declared_in = "effects[]", .conformance_test = "gds_effect_fog_observed" },
    .{ .id = "video.z_buffer", .kind = .boolean, .declared_in = "effects[]", .conformance_test = "gds_effect_z_buffer_observed" },
    .{ .id = "video.palette_swap_per_frame", .kind = .boolean, .declared_in = "effects[]", .conformance_test = "gds_effect_palette_swap_per_frame_observed" },
    .{ .id = "audio.psg", .kind = .boolean, .declared_in = "ral.provides_capabilities", .conformance_test = "conform_audio_psg_tone_observed" },
    .{ .id = "audio.ym2612", .kind = .boolean, .declared_in = "ral.provides_capabilities", .conformance_test = "conform_audio_ym2612_channel_observed" },
    .{ .id = "audio.adpcm", .kind = .boolean, .declared_in = "ral.provides_capabilities", .conformance_test = "conform_audio_adpcm_decode_observed" },
    .{ .id = "input.gamepad_3btn", .kind = .boolean, .declared_in = "ral.provides_capabilities", .conformance_test = "conform_input_gamepad_3btn_observed" },
    .{ .id = "input.gamepad_6btn", .kind = .boolean, .declared_in = "ral.provides_capabilities", .conformance_test = "conform_input_gamepad_6btn_observed" },
    .{ .id = "runtime.vblank_irq", .kind = .boolean, .declared_in = "ral.provides_capabilities", .conformance_test = "conform_runtime_vblank_irq_fires" },
    .{ .id = "runtime.hblank_irq", .kind = .boolean, .declared_in = "ral.provides_capabilities", .conformance_test = "conform_runtime_hblank_irq_fires" },
    .{ .id = "runtime.dma", .kind = .boolean, .declared_in = "ral.provides_capabilities", .conformance_test = "conform_runtime_dma_transfers" },
    .{ .id = "runtime.deterministic_timing", .kind = .boolean, .declared_in = "cpu[].cycle_model", .conformance_test = "conform_runtime_timing_is_deterministic", .notes = "Falso quando cycle_model != exact." },
    .{ .id = "runtime.lua_scripting", .kind = .boolean, .declared_in = "ral.provides_capabilities", .conformance_test = "conform_runtime_lua_evaluates_expression", .notes = "Exige >=32 bits e >=64 KiB de RAM. Nunca em 8/16 bits." },
    .{ .id = "runtime.debug_overlay", .kind = .boolean, .declared_in = "ral.provides_capabilities", .conformance_test = "conform_runtime_debug_overlay_renders" },
    .{ .id = "storage.sram", .kind = .count, .unit = "bytes", .declared_in = "memory.regions[kind=save_ram]", .conformance_test = "conform_storage_sram_roundtrip" },
    .{ .id = "math.fast_div", .kind = .boolean, .declared_in = "cpu[].core", .conformance_test = "conform_math_div_is_instruction", .notes = "Falso no 68000 e em qualquer 8 bits: divisao e chamada de libgcc." },
};

pub fn find(id: []const u8) ?Capability {
    for (all) |capability| {
        if (std.mem.eql(u8, capability.id, id)) return capability;
    }
    return null;
}

pub fn domainOf(id: []const u8) ?Domain {
    const dot = std.mem.indexOfScalar(u8, id, '.') orelse return null;
    return std.meta.stringToEnum(Domain, id[0..dot]);
}

/// Aceita `dominio.nome`, `dominio.nome >= N`, `dominio.nome <= N`.
pub fn parseRequirement(text: []const u8) struct { id: []const u8, ok: bool } {
    const cut = std.mem.indexOfAny(u8, text, "<>=") orelse
        return .{ .id = std.mem.trim(u8, text, " "), .ok = true };
    const id = std.mem.trim(u8, text[0..cut], " ");
    return .{ .id = id, .ok = find(id) != null };
}

test "vocabulario nao tem ids duplicados" {
    for (all, 0..) |capability, index| {
        for (all[index + 1 ..]) |other| {
            try std.testing.expect(!std.mem.eql(u8, capability.id, other.id));
        }
    }
}

test "toda capability tem teste e dominio valido" {
    for (all) |capability| {
        try std.testing.expect(capability.conformance_test.len > 0);
        try std.testing.expect(domainOf(capability.id) != null);
        try std.testing.expect(find(capability.id) != null);
    }
}
