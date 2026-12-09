// SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0
// MECHA — alvo Game Boy Advance.
// Norma: docs/specs/ads-spec.md · Schema: src/build/model.zig (ADR 0008)
.{
    .schema = "mecha.ads/1",
    .id = "nintendo.gba",
    .status = .validated,

    .meta = .{
        .display_name = "Game Boy Advance",
        .vendor = "nintendo",
        .family = "gba",
        .release_year = 2001,
        .discontinued_year = 2010,
        .generation = 6,
        .variants = .{
            .{ .id = "ags", .diff = "GBA SP: sem Link Port traseiro, mesma arquitetura." },
            .{ .id = "gba_micro", .diff = "Sem link port; ROMs de 32 MiB seguem validas." },
        },
        .references = .{
            "https://problemkaputt.de/gbatek.htm",
            "https://www.copetti.org/writings/consoles/game-boy-advance/",
        },
    },

    .cpu = .{
        .{
            .id = "main",
            .role = .main,
            .core = "arm.arm7tdmi",
            .isa_profile = "armv4t",
            .clock_hz = 16777216,
            .endianness = .little,
            .address_bus_bits = 32,
            .data_bus_bits = 32,
            .native_word_bits = 32,
            .registers = .{ .general_purpose = 16, .float = 0, .vector = 0 },
            .has_mmu = false,
            .has_fpu = false,
            .ieee754 = false,
            .cycle_model = .approx,
            .isr_vectors = 8,
            .notes = "Sem FPU e sem divisor de hardware: divisao inteira custa ~100+ ciclos.",
        },
    },

    .memory = .{
        .address_space_bytes = 4294967296,
        .regions = .{
            .{ .id = "rom", .kind = .cartridge_rom, .base = 0x08000000, .size = 0x2000000, .writable = false, .executable = true },
            .{ .id = "ewram", .kind = .work_ram, .base = 0x02000000, .size = 0x40000, .writable = true, .executable = true, .default_allocator = true },
            .{ .id = "iwram", .kind = .scratchpad, .base = 0x03000000, .size = 0x8000, .writable = true, .executable = true },
            .{ .id = "palette", .kind = .video_ram, .base = 0x05000000, .size = 0x400, .writable = true },
            .{ .id = "vram", .kind = .video_ram, .base = 0x06000000, .size = 0x18000, .writable = true },
            .{ .id = "oam", .kind = .video_ram, .base = 0x07000000, .size = 0x400, .writable = true },
            .{ .id = "io", .kind = .io_registers, .base = 0x04000000, .size = 0x400, .writable = true },
            .{ .id = "save_ram", .kind = .save_ram, .base = 0x0E000000, .size = 0x8000, .writable = true },
        },
        .stack = .{ .region = "iwram", .size = 0x8000, .grows = .down, .alignment_bytes = 4 },
        .heap = .{ .region = "ewram", .alignment_bytes = 4, .policy = .first_fit, .reserved_from_stack = true },
        .io_map = .{
            .{ .id = "dispcnt", .base = 0x04000000, .size = 0x02, .access = .read_write },
            .{ .id = "dispstat", .base = 0x04000004, .size = 0x02, .access = .read_write },
            .{ .id = "vcount", .base = 0x04000006, .size = 0x02, .access = .read },
            .{ .id = "bg0cnt", .base = 0x04000008, .size = 0x0E, .access = .read_write },
            .{ .id = "bldy", .base = 0x04000054, .size = 0x02, .access = .read_write },
            .{ .id = "keyinput", .base = 0x04000130, .size = 0x02, .access = .read },
            .{ .id = "dma3", .base = 0x040000D4, .size = 0x0C, .access = .read_write },
            .{ .id = "sound1", .base = 0x04000060, .size = 0x20, .access = .read_write },
        },
    },

    .bus = .{
        .word_size_bytes = 4,
        .max_transfer_bytes = 4,
        .wait_states = .{ .rom_ws0 = 3, .rom_ws1 = 1, .rom_ws2 = 1, .rom_sram = 4 },
        .coherency = .none,
        .dma_channels = .{
            .{ .id = "dma0", .max_bytes = 0x8000, .trigger = .software, .alignment_bytes = 4 },
            .{ .id = "dma1", .max_bytes = 0x8000, .trigger = .vblank, .alignment_bytes = 4 },
            .{ .id = "dma2", .max_bytes = 0x8000, .trigger = .hblank, .alignment_bytes = 4 },
            .{ .id = "dma3", .max_bytes = 0x10000, .trigger = .software, .alignment_bytes = 4 },
        },
    },

    .toolchain = .{
        .family = .gcc,
        .target_triple = "arm-none-eabi",
        .abi = "mecha.arm.bare.eabi",
        .source_abi = "mecha.abi/1",
        .assembler = .gas,
        .linker = "ld",
        .c_standard = "c99",
        .freestanding = true,
        .flags = .{
            .compile = .{
                "-mthumb", "-mthumb-interwork", "-mcpu=arm7tdmi", "-mtune=arm7tdmi",
                "-ffreestanding", "-fomit-frame-pointer", "-fno-common",
            },
            .link = .{ "-nostdlib", "-Wl,--gc-sections", "-Wl,-Map,{out}.map" },
        },
        .linker_script = "targets/gba/link.ld",
        .startup_source = "targets/gba/ral/startup.S",
        .provided_libraries = .{"libgcc"},
        .toolchain_source = "https://github.com/devkitPro/installer/releases",
        .toolchain_version_pin = "13.2.0",
    },

    .boot = .{
        .entry_symbol = "mecha_ral_entry",
        .vector_table = .{ .region = "rom", .offset = 0x000000, .entries = 8, .format = "arm-branch-table" },
        .header = .{
            .kind = "gba-cart-header",
            .size_bytes = 0x00C0,
            .fields = .{
                "rom_entry_point", "nintendo_logo", "game_title", "game_code",
                "maker_code", "fixed_value_0x96", "main_unit_code", "device_type",
                "reserved_area", "software_version", "complement_check",
            },
        },
        .reset_behavior = .entry_at_fixed_address,
        .bios_required = false,
        .initial_stack_pointer = "region:iwram:end",
    },

    .artifacts = .{
        .{
            .id = "rom",
            .kind = .binary,
            .format = "raw",
            .path = "build/gba/{game}.gba",
            .extension = ".gba",
            .endianness = .little,
            .pad_to_alignment = 4,
            .pad_byte = 0xFF,
            .size_limits = .{ .min = 0xC0, .max = 0x2000000 },
        },
        .{ .id = "elf", .kind = .elf, .path = "build/gba/{game}.elf" },
        .{ .id = "map", .kind = .map, .path = "build/gba/{game}.map" },
    },

    .constraints = .{
        .{
            .id = "rom_starts_at_cart_bus",
            .description = "O cartucho responde em 0x08000000; o header comeca no offset 0.",
            .check = .region_starts_at,
            .args = .{ .region = "rom", .base = 0x08000000 },
            .enforced_at = .build,
        },
        .{
            .id = "rom_size_is_multiple_of_4",
            .description = "Barramento de 32 bits exige alinhamento de 4 bytes no fim do cartucho.",
            .check = .artifact_size_multiple_of,
            .args = .{ .artifact = "rom", .multiple_of = 4 },
            .enforced_at = .build,
        },
        .{
            .id = "vram_size_matches_gds",
            .description = "vram.size_bytes do .gds deve ser 0x18000.",
            .check = .region_size_equals,
            .args = .{ .region = "vram", .size = 0x18000 },
            .enforced_at = .build,
        },
        .{
            .id = "palette_entries_match_gds",
            .description = "512 entradas de paleta (256 BG + 256 OBJ).",
            .check = .declared_in_gds,
            .args = .{ .gds_field = "color.palette.entries", .equals = 512 },
            .enforced_at = .build,
        },
    },

    .ral = .{
        .module = "mecha_ral_gba",
        .sources = .{ "targets/gba/ral/*.c", "targets/gba/ral/*.S" },
        .requires_capabilities = .{ "video.planes >= 4", "video.sprites_per_line >= 128" },
        .provides_capabilities = .{
            "runtime.vblank_irq", "runtime.hblank_irq", "runtime.dma",
            "video.rotation_scaling",
        },
    },
}
