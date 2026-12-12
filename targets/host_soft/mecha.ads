// SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0
// MECHA — alvo host de software: mesmo PC, caminho de video sem GPU.
// Norma: docs/specs/ads-spec.md · Schema: src/build/model.zig (ADR 0008)
//
// Existe porque `mecha.host` declara `rasterizer_programmable`, que exige GPU (SDL3).
// Sem GPU disponivel nao ha RAL verificavel. Este alvo usa o MESMO hardware e um
// caminho de video por software, que e deterministico e roda em CI sem display.
.{
    .schema = "mecha.ads/1",
    .id = "mecha.host_soft",
    .status = .validated,

    .meta = .{
        .display_name = "Host (software, sem GPU)",
        .vendor = "mecha",
        .family = "host_soft",
        .release_year = 2026,
        .generation = 9,
        .references = .{
            "https://wiki.osdev.org/System_V_ABI",
            "docs/specs/asset-format.md",
        },
        .license_note = "Alvo de referencia e de CI. Sem dependencia externa.",
    },

    .cpu = .{
        .{
            .id = "main",
            .role = .main,
            .core = "intel.x86_64",
            .isa_profile = "x86-64-v2",
            .clock_hz = 3000000000,
            .endianness = .little,
            .address_bus_bits = 48,
            .data_bus_bits = 64,
            .native_word_bits = 64,
            .registers = .{ .general_purpose = 16, .float = 16, .vector = 32 },
            .has_mmu = true,
            .has_fpu = true,
            .ieee754 = true,
            .cycle_model = .none,
            .isr_vectors = 256,
            .notes = "Renderizador por software: o custo por frame e deterministico por construcao, mas nao ha modelo de ciclos.",
        },
    },

    .memory = .{
        .address_space_bytes = 281474976710656,
        .regions = .{
            .{ .id = "rom", .kind = .cartridge_rom, .base = 0x00400000, .size = 0x40000000, .writable = false, .executable = true },
            .{ .id = "ram", .kind = .work_ram, .base = 0x100000000, .size = 0x40000000, .writable = true, .executable = false, .default_allocator = true },
        },
        .stack = .{ .region = "ram", .size = 0x800000, .grows = .down, .alignment_bytes = 16 },
        .heap = .{ .region = "ram", .alignment_bytes = 16, .policy = .first_fit, .reserved_from_stack = true },
    },

    .bus = .{
        .word_size_bytes = 8,
        .max_transfer_bytes = 64,
        .coherency = .write_through,
    },

    .toolchain = .{
        .family = .gcc,
        .target_triple = "x86_64-linux-gnu",
        .abi = "mecha.host.sysv",
        .source_abi = "mecha.abi/1",
        .assembler = .gas,
        .linker = "cc",
        .c_standard = "c99",
        .freestanding = false,
        .flags = .{
            .compile = .{ "-std=c99", "-Wall", "-Wextra", "-Wconversion", "-Werror" },
            .link = .{},
        },
        .linker_script = "targets/host_soft/link.ld",
        .startup_source = "targets/host_soft/ral/startup.c",
        .provided_libraries = .{ "libc" },
        .requires_libraries = .{},
        .toolchain_version_pin = "13.3.0",
    },

    .boot = .{
        .entry_symbol = "main",
        .reset_behavior = .entry_at_fixed_address,
        .bios_required = false,
    },

    .artifacts = .{
        .{
            .id = "binary",
            .kind = .binary,
            .path = "build/host_soft/{game}",
            .size_limits = .{ .min = 1024, .max = 1073741824 },
        },
    },

    .constraints = .{
        .{
            .id = "no_external_libraries",
            .description = "Este alvo existe para rodar em CI sem dependencia externa.",
            .check = .artifact_size_within_limits,
            .args = .{ .artifact = "binary", .max = 1073741824 },
            .enforced_at = .build,
        },
    },

    .ral = .{
        .module = "mecha_ral_host_soft",
        .sources = .{ "targets/host_soft/ral/*.c" },
        .provides_capabilities = .{},
    },
}
