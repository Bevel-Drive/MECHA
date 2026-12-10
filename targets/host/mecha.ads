// SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0
// MECHA — alvo host (PC de desenvolvimento).
// Norma: docs/specs/ads-spec.md · Schema: src/build/model.zig (ADR 0008)
.{
    .schema = "mecha.ads/1",
    .id = "mecha.host",
    .status = .validated,

    .meta = .{
        .display_name = "Host (PC de desenvolvimento)",
        .vendor = "mecha",
        .family = "host",
        .release_year = 2024,
        .generation = 9,
        .references = .{
            "https://wiki.osdev.org/System_V_ABI",
            "https://learn.microsoft.com/cpp/build/x64-software-conventions",
        },
        .license_note = "Alvo de referencia. Sem restricao de SDK.",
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
            .notes = "cycle_model none: o MECHA nao promete timing deterministico no host.",
        },
    },

    .memory = .{
        .address_space_bytes = 281474976710656,
        .regions = .{
            .{
                .id = "rom",
                .kind = .cartridge_rom,
                .base = 0x00400000,
                .size = 0x40000000,
                .writable = false,
                .executable = true,
            },
            .{
                .id = "ram",
                .kind = .work_ram,
                .base = 0x100000000,
                .size = 0x400000000,
                .writable = true,
                .executable = false,
                .default_allocator = true,
            },
        },
        .stack = .{
            .region = "ram",
            .size = 0x800000,
            .grows = .down,
            .alignment_bytes = 16,
        },
        .heap = .{
            .region = "ram",
            .alignment_bytes = 16,
            .policy = .first_fit,
            .reserved_from_stack = true,
        },
    },

    .bus = .{
        .word_size_bytes = 8,
        .max_transfer_bytes = 64,
        .coherency = .write_through,
    },

    .toolchain = .{
        .family = .clang,
        .target_triple = "aarch64-apple-darwin",
        .abi = "mecha.host.sysv",
        .source_abi = "mecha.abi/1",
        .assembler = .gas,
        .linker = "ld",
        .c_standard = "c99",
        .freestanding = true,
        .flags = .{
            .compile = .{ "-MMD", "-fno-common", "-Wall", "-Wextra", "-Wconversion" },
            .link = .{},
        },
        .linker_script = "targets/host/link.ld",
        .startup_source = "targets/host/ral/startup.c",
        .provided_libraries = .{ "libc", "libm" },
        .requires_libraries = .{ "SDL3" },
        .toolchain_version_pin = "21.0.0",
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
            .format = "macho",
            .path = "build/host/{game}",
            .size_limits = .{ .min = 1024, .max = 1073741824 },
        },
        .{
            .id = "symbols",
            .kind = .symbols,
            .path = "build/host/{game}.dSYM",
        },
    },

    .constraints = .{
        .{
            .id = "host_stack_is_at_least_8mib",
            .description = "O host precisa de pilha suficiente para o boot debug.",
            .check = .region_size_equals,
            .args = .{ .region = "ram", .min_size = 0x800000 },
            .enforced_at = .build,
        },
    },

    .ral = .{
        .module = "mecha_ral_host",
        .sources = .{ "targets/host/ral/*.c" },
        .provides_capabilities = .{
            "runtime.vblank_irq",
            "runtime.lua_scripting",
            "runtime.debug_overlay",
            "math.fast_div",
        },
    },
}
