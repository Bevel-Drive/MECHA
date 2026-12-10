// SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0
// MECHA — alvo Sega Mega Drive / Genesis.
// Norma: docs/specs/ads-spec.md, docs/specs/abi-m68k-bare.md
// Schema: src/build/model.zig (ADR 0008)
.{
    .schema = "mecha.ads/1",
    .id = "sega.genesis",
    .status = .validated,

    .meta = .{
        .display_name = "Sega Mega Drive / Genesis",
        .vendor = "sega",
        .family = "genesis",
        .release_year = 1988,
        .discontinued_year = 1997,
        .generation = 4,
        .variants = .{
            .{ .id = "pal", .diff = "320x224 interlace opcional, refresh 49.70 Hz, 313 scanlines." },
            .{ .id = "genesis_2", .diff = "Sem diferencas de arquitetura; apenas custo reduzido." },
            .{ .id = "nomad", .diff = "Portatil; mesma arquitetura, sem saida RF." },
        },
        .references = .{
            "https://plutiedev.com/megadrive",
            "https://wiki.megadrive.org/index.php?title=VDP_Registers",
            "https://github.com/Stephane-D/SGDK",
        },
    },

    .cpu = .{
        .{
            .id = "main",
            .role = .main,
            .core = "motorola.m68000",
            .isa_profile = "68000",
            .clock_hz = 7670453,
            .endianness = .big,
            .address_bus_bits = 24,
            .data_bus_bits = 16,
            .native_word_bits = 32,
            .registers = .{ .general_purpose = 16, .float = 0, .vector = 0 },
            .has_mmu = false,
            .has_fpu = false,
            .ieee754 = false,
            .cycle_model = .approx,
            .isr_vectors = 7,
            .notes = "Acesso de byte em endereco impar e Address Error. Sem multiplicador de 32 bits.",
        },
        .{
            .id = "sound",
            .role = .sound,
            .core = "zilog.z80",
            .isa_profile = "z80",
            .clock_hz = 3579545,
            .endianness = .little,
            .address_bus_bits = 16,
            .data_bus_bits = 8,
            .native_word_bits = 8,
            .registers = .{ .general_purpose = 8, .float = 0, .vector = 0 },
            .has_mmu = false,
            .has_fpu = false,
            .ieee754 = false,
            .cycle_model = .approx,
            .notes = "RAM propria de 8 KiB; comunica-se com o 68000 por registradores do barramento.",
        },
    },

    .memory = .{
        .address_space_bytes = 16777216,
        .regions = .{
            .{ .id = "rom", .kind = .cartridge_rom, .base = 0x000000, .size = 0x400000, .writable = false, .executable = true },
            .{ .id = "ram", .kind = .work_ram, .base = 0xFF0000, .size = 0x010000, .writable = true, .executable = true, .default_allocator = true },
            .{ .id = "z80_ram", .kind = .audio_ram, .base = 0xA00000, .size = 0x002000, .writable = true, .executable = true },
            .{ .id = "vdp", .kind = .io_registers, .base = 0xC00000, .size = 0x000010, .writable = true },
            .{ .id = "z80_busreq", .kind = .io_registers, .base = 0xA11100, .size = 0x000002, .writable = true },
            .{ .id = "save_ram", .kind = .save_ram, .base = 0x200000, .size = 0x010000, .writable = true, .allow_overlay = true },
        },
        .stack = .{ .region = "ram", .size = 0x1000, .grows = .down, .alignment_bytes = 2 },
        // 64 KiB de RAM total: alocador dinamico nao existe neste alvo (MSL R13).
        .heap = .{ .region = "ram", .alignment_bytes = 2, .policy = .none, .reserved_from_stack = true },
        .io_map = .{
            .{ .id = "vdp_data", .base = 0xC00000, .size = 0x02, .access = .read_write, .notes = "palavra" },
            .{ .id = "vdp_control", .base = 0xC00004, .size = 0x02, .access = .read_write },
            .{ .id = "vdp_hv", .base = 0xC00008, .size = 0x04, .access = .read },
            .{ .id = "psg", .base = 0xC00011, .size = 0x01, .access = .write },
            .{ .id = "ym2612_a0", .base = 0x4000, .size = 0x02, .access = .write },
            .{ .id = "gamepad_1", .base = 0xA10003, .size = 0x01, .access = .read },
            .{ .id = "gamepad_2", .base = 0xA10005, .size = 0x01, .access = .read },
        },
    },

    .bus = .{
        .word_size_bytes = 2,
        .max_transfer_bytes = 2,
        .wait_states = .{ .rom = 0, .ram = 0, .vdp = 2 },
        .coherency = .none,
        .dma_channels = .{
            .{ .id = "dma_68k_to_vram", .source = "ram", .dest = "video_ram", .max_bytes = 0x10000, .trigger = .software, .alignment_bytes = 2 },
            .{ .id = "dma_68k_to_cram", .source = "ram", .dest = "video_ram", .max_bytes = 0x80, .trigger = .software, .alignment_bytes = 2 },
        },
    },

    .toolchain = .{
        .family = .gcc,
        .target_triple = "m68k-elf",
        .abi = "mecha.m68k.bare.big_endian",
        .source_abi = "mecha.abi/1",
        .assembler = .gas,
        .linker = "ld",
        .c_standard = "c99",
        .freestanding = true,
        .flags = .{
            .compile = .{
                "-m68000", "-ffreestanding", "-fomit-frame-pointer",
                "-fno-common", "-fno-stack-protector",
            },
            .link = .{ "-nostdlib", "-Wl,--gc-sections", "-Wl,-Map,{out}.map" },
        },
        .linker_script = "targets/genesis/link.ld",
        .startup_source = "targets/genesis/ral/startup.S",
        .provided_libraries = .{"libgcc"},
        .toolchain_source = "https://github.com/Stephane-D/SGDK",
        .toolchain_version_pin = "2.00",
    },

    .boot = .{
        .entry_symbol = "mecha_ral_entry",
        .vector_table = .{ .region = "rom", .offset = 0x000000, .entries = 64, .format = "m68k-auto-vector" },
        .header = .{
            .kind = "sega-cart-header",
            .size_bytes = 0x0100,
            .fields = .{
                "initial_stack_pointer", "initial_program_counter", "console_name",
                "copyright", "domestic_name", "overseas_name", "serial_number",
                "checksum", "io_support", "rom_start", "rom_end", "region",
            },
        },
        .reset_behavior = .vector_fetch,
        .bios_required = false,
        .initial_stack_pointer = "region:ram:end",
    },

    .artifacts = .{
        .{
            .id = "rom",
            .kind = .binary,
            .format = "raw",
            .path = "build/genesis/{game}.bin",
            .extension = ".bin",
            .endianness = .big,
            .pad_to_alignment = 2,
            .pad_byte = 0xFF,
            .size_limits = .{ .min = 0x200, .max = 0x400000 },
        },
        .{ .id = "elf", .kind = .elf, .path = "build/genesis/{game}.elf" },
        .{ .id = "map", .kind = .map, .path = "build/genesis/{game}.map" },
    },

    .constraints = .{
        .{
            .id = "rom_even_length",
            .description = "Tamanho do ROM deve ser multiplo de 2 (barramento de 16 bits).",
            .check = .artifact_size_multiple_of,
            .args = .{ .artifact = "rom", .multiple_of = 2 },
            .enforced_at = .build,
        },
        .{
            .id = "vector_table_at_zero",
            .description = "O 68000 busca SP e PC nos primeiros 8 bytes do ROM.",
            .check = .region_starts_at,
            .args = .{ .region = "rom", .base = 0x000000 },
            .enforced_at = .build,
        },
        .{
            .id = "ram_is_64kib",
            .description = "Work RAM do Genesis tem exatamente 64 KiB.",
            .check = .region_size_equals,
            .args = .{ .region = "ram", .size = 0x010000 },
            .enforced_at = .build,
        },
        .{
            .id = "sprites_per_scanline_declared",
            .description = "O VDP avalia no maximo 20 sprites por scanline; deve estar no .gds.",
            .check = .declared_in_gds,
            .args = .{ .gds_field = "sprites.max_per_scanline", .max = 20 },
            .enforced_at = .conformance,
        },
    },

    .ral = .{
        .module = "mecha_ral_genesis",
        .sources = .{ "targets/genesis/ral/*.c", "targets/genesis/ral/*.S" },
        .requires_capabilities = .{ "video.planes >= 2", "video.sprites_per_line >= 20", "audio.psg" },
        .provides_capabilities = .{
            "runtime.vblank_irq", "runtime.hblank_irq", "runtime.dma",
            "video.shadow_highlight", "audio.ym2612", "audio.psg",
            "input.gamepad_3btn",
        },
    },
}
