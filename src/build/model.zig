// SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0
//! MECHA — modelo tipado e validacao de `.ads` / `.gds`.
//!
//! Norma: docs/specs/ads-spec.md e docs/specs/gds-spec.md
//! Este arquivo E o schema: as regras estruturais vivem nos tipos Zig e as regras
//! semanticas nas funcoes `validate*`. Ver ADR 0008.
//!
//! Nenhuma dependencia externa. Nenhum interpretador de schema generico.
const std = @import("std");
const capabilities = @import("capabilities.zig");

// ---------------------------------------------------------------------------
// Repositorio de diagnosticos
// ---------------------------------------------------------------------------

pub const max_diagnostics = 64;

pub const Diagnostic = struct {
    // O caminho e copiado: guardar um slice apontando para um buffer de
    // iteracao faz o diagnostico apontar para o proximo alvo.
    file_buffer: [128]u8 = undefined,
    file_len: usize = 0,
    buffer: [192]u8 = undefined,
    len: usize = 0,

    pub fn file(self: *const Diagnostic) []const u8 {
        return self.file_buffer[0..self.file_len];
    }

    pub fn text(self: *const Diagnostic) []const u8 {
        return self.buffer[0..self.len];
    }
};

pub const Reporter = struct {
    items: [max_diagnostics]Diagnostic = @splat(.{}),
    count: usize = 0,

    pub fn add(self: *Reporter, file: []const u8, comptime fmt: []const u8, args: anytype) void {
        if (self.count >= max_diagnostics) return;
        var diag = Diagnostic{};
        const path = std.fmt.bufPrint(&diag.file_buffer, "{s}", .{file}) catch
            &diag.file_buffer;
        diag.file_len = path.len;
        const written = std.fmt.bufPrint(&diag.buffer, fmt, args) catch {
            diag.len = 0;
            return;
        };
        diag.len = written.len;
        self.items[self.count] = diag;
        self.count += 1;
    }

    pub fn hasErrors(self: *const Reporter) bool {
        return self.count > 0;
    }
};

// ---------------------------------------------------------------------------
// Enums compartilhados (vocabulario fechado)
// ---------------------------------------------------------------------------

pub const Status = enum { draft, validated, bootable, playable, certified };
pub const Endianness = enum { little, big, bi };
pub const CpuRole = enum { main, sound, io, coprocessor, dsp };
pub const CycleModel = enum { exact, approx, none };
pub const RegionKind = enum {
    cartridge_rom, work_ram, video_ram, audio_ram, save_ram,
    cd_rom, boot_rom, io_registers, dma_buffer, scratchpad, external_bus,
};
pub const IoAccess = enum { read, write, read_write };
pub const HeapPolicy = enum { first_fit, none };
pub const ToolchainFamily = enum {
    gcc, clang, cc65, sdcc, @"wla-dx", @"llvm-mos", @"tcc-816",
};
pub const Assembler = enum { gas, ca65, wla, nasm, integrated };
pub const ResetBehavior = enum { vector_fetch, entry_at_fixed_address, bios_handoff };
pub const ArtifactKind = enum {
    binary, elf, map, symbols, iso, @"cue_bin", dol, xex, cia, nro,
};
pub const ConstraintCheck = enum {
    artifact_size_multiple_of, artifact_size_within_limits,
    region_starts_at, region_size_equals, declared_in_gds,
};
pub const EnforcedAt = enum { build, conformance };

pub const PipelineModel = enum {
    tile_sprite_scanline, framebuffer_chunky,
    rasterizer_fixed, rasterizer_programmable,
};
pub const ChannelOrder = enum { RGB, BGR, GRB };
pub const TileFormat = enum { planar, chunky, @"packed" };
pub const SpriteMode = enum { hardware_oam, software, none };
pub const PerLineOverflow = enum { drop, flicker, undefined };
pub const CollisionMode = enum { hardware, software, none };
pub const VramAllocation = enum { static, dynamic, none };
pub const VramCpuAccess = enum { byte_only, word_only, any };
pub const VramKind = enum { tiles, oam, table, framebuffer, buffer };
pub const Effect = enum {
    hscroll_per_scanline, vscroll_per_scanline, window, shadow_highlight,
    priority_blend, interlace, mosaic, color_math_add, color_math_sub,
    alpha_blend, rotation_scaling, perspective_correction, fog,
    z_buffer, palette_swap_per_frame,
};

// ---------------------------------------------------------------------------
// ADS
// ---------------------------------------------------------------------------

pub const Variant = struct {
    id: []const u8,
    diff: []const u8 = "",
};

pub const Meta = struct {
    display_name: []const u8 = "",
    vendor: []const u8 = "",
    family: []const u8 = "",
    release_year: i32 = 0,
    discontinued_year: ?i32 = null,
    generation: u8 = 0,
    variants: []const Variant = &.{},
    references: []const []const u8 = &.{},
    license_note: ?[]const u8 = null,
};

pub const Registers = struct {
    general_purpose: u16 = 0,
    float: u16 = 0,
    vector: u16 = 0,
};

pub const Cpu = struct {
    id: []const u8 = "",
    role: CpuRole = .main,
    core: []const u8 = "",
    isa_profile: []const u8 = "",
    clock_hz: u64 = 0,
    endianness: Endianness = .little,
    address_bus_bits: u8 = 0,
    data_bus_bits: u16 = 0,
    native_word_bits: u16 = 0,
    registers: ?Registers = null,
    has_mmu: bool = false,
    has_fpu: bool = false,
    ieee754: bool = true,
    coprocessors: []const []const u8 = &.{},
    cycle_model: CycleModel = .none,
    isr_vectors: ?u16 = null,
    notes: ?[]const u8 = null,
};

pub const Region = struct {
    id: []const u8 = "",
    kind: RegionKind = .work_ram,
    base: u64 = 0,
    size: u64 = 0,
    writable: bool = false,
    executable: bool = false,
    cacheable: bool = false,
    default_allocator: bool = false,
    allow_overlay: bool = false,
};

pub const StackSpec = struct {
    region: []const u8 = "",
    size: u64 = 0,
    grows: enum { down, up } = .down,
    alignment_bytes: u16 = 0,
};

pub const HeapSpec = struct {
    region: []const u8 = "",
    alignment_bytes: u16 = 0,
    policy: HeapPolicy = .none,
    reserved_from_stack: bool = false,
};

pub const IoEntry = struct {
    id: []const u8 = "",
    base: u64 = 0,
    size: u64 = 0,
    access: IoAccess = .read_write,
    notes: ?[]const u8 = null,
};

pub const Memory = struct {
    address_space_bytes: u64 = 0,
    regions: []const Region = &.{},
    stack: StackSpec = .{},
    heap: ?HeapSpec = null,
    io_map: []const IoEntry = &.{},
};

pub const DmaChannel = struct {
    id: []const u8 = "",
    source: ?[]const u8 = null,
    dest: ?[]const u8 = null,
    max_bytes: u64 = 0,
    trigger: enum { software, vblank, hblank, external } = .software,
    alignment_bytes: u16 = 0,
};

pub const Bus = struct {
    word_size_bytes: u8 = 1,
    max_transfer_bytes: u64 = 0,
    wait_states: ?WaitStates = null,
    dma_channels: []const DmaChannel = &.{},
    coherency: enum { none, write_through, icache_flush_required } = .none,
};

pub const WaitStates = struct {
    rom: ?u16 = null,
    ram: ?u16 = null,
    vdp: ?u16 = null,
    rom_ws0: ?u16 = null,
    rom_ws1: ?u16 = null,
    rom_ws2: ?u16 = null,
    rom_sram: ?u16 = null,
};

pub const Flags = struct {
    compile: []const []const u8 = &.{},
    link: []const []const u8 = &.{},
};

pub const Toolchain = struct {
    family: ToolchainFamily = .gcc,
    target_triple: []const u8 = "",
    abi: []const u8 = "",
    source_abi: []const u8 = "",
    assembler: ?Assembler = null,
    linker: []const u8 = "",
    c_standard: []const u8 = "c99",
    freestanding: bool = true,
    flags: Flags = .{},
    linker_script: []const u8 = "",
    startup_source: []const u8 = "",
    provided_libraries: []const []const u8 = &.{},
    requires_libraries: []const []const u8 = &.{},
    toolchain_source: ?[]const u8 = null,
    toolchain_version_pin: ?[]const u8 = null,
};

pub const VectorTable = struct {
    region: []const u8 = "",
    offset: u64 = 0,
    entries: u32 = 0,
    format: []const u8 = "",
};

pub const CartHeader = struct {
    kind: []const u8 = "",
    size_bytes: u32 = 0,
    fields: []const []const u8 = &.{},
};

pub const Boot = struct {
    entry_symbol: []const u8 = "",
    vector_table: ?VectorTable = null,
    header: ?CartHeader = null,
    reset_behavior: ResetBehavior = .entry_at_fixed_address,
    bios_required: bool = false,
    initial_stack_pointer: ?[]const u8 = null,
};

pub const SizeLimits = struct {
    min: ?u64 = null,
    max: ?u64 = null,
};

pub const Artifact = struct {
    id: []const u8 = "",
    kind: ArtifactKind = .binary,
    format: ?[]const u8 = null,
    path: []const u8 = "",
    extension: ?[]const u8 = null,
    endianness: ?enum { little, big } = null,
    pad_to_alignment: ?u16 = null,
    pad_byte: ?u8 = null,
    size_limits: ?SizeLimits = null,
};

pub const ConstraintArgs = struct {
    artifact: ?[]const u8 = null,
    multiple_of: ?u64 = null,
    region: ?[]const u8 = null,
    base: ?u64 = null,
    size: ?u64 = null,
    min_size: ?u64 = null,
    gds_field: ?[]const u8 = null,
    equals: ?u64 = null,
    max: ?u64 = null,
};

pub const Constraint = struct {
    id: []const u8 = "",
    description: []const u8 = "",
    check: ConstraintCheck = .artifact_size_multiple_of,
    args: ConstraintArgs = .{},
    enforced_at: EnforcedAt = .build,
};

pub const Ral = struct {
    module: []const u8 = "",
    sources: []const []const u8 = &.{},
    requires_capabilities: []const []const u8 = &.{},
    provides_capabilities: []const []const u8 = &.{},
};

pub const Ads = struct {
    /// Campos que o `.ads` DEVE declarar (ads-spec.md §3). Consumido pelo emissor de
    /// schema e, futuramente, pelo validador.
    pub const required = .{
        "schema", "id", "status", "meta", "cpu", "memory", "bus",
        "toolchain", "boot", "artifacts",
    };

    schema: []const u8 = "",
    id: []const u8 = "",
    status: Status = .draft,
    meta: Meta = .{},
    cpu: []const Cpu = &.{},
    memory: Memory = .{},
    bus: Bus = .{},
    toolchain: Toolchain = .{},
    boot: Boot = .{},
    artifacts: []const Artifact = &.{},
    constraints: []const Constraint = &.{},
    ral: ?Ral = null,

    pub fn regionById(self: *const Ads, id: []const u8) ?*const Region {
        for (self.memory.regions) |*region| {
            if (std.mem.eql(u8, region.id, id)) return region;
        }
        return null;
    }

    pub fn artifactById(self: *const Ads, id: []const u8) ?*const Artifact {
        for (self.artifacts) |*artifact| {
            if (std.mem.eql(u8, artifact.id, id)) return artifact;
        }
        return null;
    }
};

// ---------------------------------------------------------------------------
// GDS
// ---------------------------------------------------------------------------

pub const Dimension = struct {
    width: u32 = 0,
    height: u32 = 0,
};

pub const TileDimension = struct {
    width_tiles: u32 = 0,
    height_tiles: u32 = 0,
};

pub const Overscan = struct {
    top: u32 = 0,
    bottom: u32 = 0,
    left: u32 = 0,
    right: u32 = 0,
};

pub const Video = struct {
    pipeline_model: PipelineModel = .tile_sprite_scanline,
    base_resolution: Dimension = .{},
    resolutions: []const Dimension = &.{},
    scanlines_per_frame: u32 = 0,
    refresh_hz: f64 = 0,
    overscan: ?Overscan = null,
    frames_max_lag: u8 = 0,
    interlace: enum { none, optional, forced } = .none,
};

pub const Palette = struct {
    entries: u32 = 0,
    simultaneous: u32 = 0,
    bits_per_channel: u8 = 0,
    channel_order: ChannelOrder = .BGR,
    index_zero_is_transparent: bool = false,
    palettes_selectable: u32 = 1,
};

pub const Output = struct {
    bits_per_pixel: u8 = 0,
    dithering_available: bool = false,
};

pub const Quantization = struct {
    method: enum { median_cut, octree, kmeans, none } = .median_cut,
    gamma: f64 = 2.2,
};

pub const Color = struct {
    model: enum { indexed, rgb_direct } = .indexed,
    palette: ?Palette = null,
    output: Output = .{},
    quantization: ?Quantization = null,
};

pub const Tiles = struct {
    format: TileFormat = .planar,
    bits_per_pixel: u8 = 0,
    plane_order: []const u16 = &.{},
    interleaved: bool = false,
    native_size: Dimension = .{},
    sizes_available: []const Dimension = &.{},
    flip_h: bool = false,
    flip_v: bool = false,
    per_tile_flags: []const []const u8 = &.{},
};

pub const Framebuffer = struct {
    bits_per_pixel: u8 = 0,
    is_double_buffered: bool = false,
    cpu_pixels_per_frame_budget: u64 = 0,
    cpu_write_strategy: enum { direct, staged, dma } = .direct,
};

pub const Raster = struct {
    shader_stages: []const enum { vertex, fragment, geometry, compute } = &.{},
    shader_language: ?[]const u8 = null,
    depth_buffer: bool = false,
    z_precision_bits: u8 = 0,
    max_triangles_per_frame: u64 = 0,
    texture_formats: []const []const u8 = &.{},
    blend_modes: []const []const u8 = &.{},
};

pub const EntryField = struct {
    field: []const u8 = "",
    bits: u8 = 0,
};

pub const Plane = struct {
    id: []const u8 = "",
    name: ?[]const u8 = null,
    max_size: TileDimension = .{},
    scroll: ?Scroll = null,
    entry_bits: u8 = 0,
    entry_layout: []const EntryField = &.{},
    transform: []const enum { none, translate, rotate, scale } = &.{},
    notes: ?[]const u8 = null,
};

pub const Scroll = struct {
    hscroll_per_line: bool = false,
    vscroll_per_scanline: bool = false,
    hscroll_native: bool = false,
};

pub const SpriteSizeRange = struct {
    min: Dimension = .{},
    max: Dimension = .{},
};

pub const PositionEncoding = struct {
    x_offset: i32 = 0,
    y_offset: i32 = 0,
    wraps: bool = false,
};

pub const Sprites = struct {
    mode: SpriteMode = .hardware_oam,
    max_per_frame: u32 = 0,
    max_per_scanline: u32 = 0,
    max_pixels_per_line: ?u32 = null,
    size_range: ?SpriteSizeRange = null,
    attributes: []const []const u8 = &.{},
    position_encoding: ?PositionEncoding = null,
    per_line_overflow: PerLineOverflow = .undefined,
    collision: CollisionMode = .none,
    oam_upload_cost_bytes: u32 = 0,
    notes: ?[]const u8 = null,
};

pub const VramSlot = struct {
    id: []const u8 = "",
    offset: u64 = 0,
    size: u64 = 0,
    kind: VramKind = .tiles,
    /// Slots mutuamente exclusivos (ex.: modos de bitmap do GBA) declaram
    /// allow_overlay. Sobreposicao so e erro quando nenhum dos dois permite.
    allow_overlay: bool = false,
};

pub const VramAccess = struct {
    cpu: VramCpuAccess = .any,
    dma: bool = false,
    alignment_bytes: u16 = 1,
};

pub const Vram = struct {
    size_bytes: u64 = 0,
    addressable_bytes: ?u64 = null,
    access: ?VramAccess = null,
    layout: []const VramSlot = &.{},
    allocation: VramAllocation = .static,
    notes: ?[]const u8 = null,
};

pub const GdsLimit = struct {
    id: []const u8 = "",
    value: u64 = 0,
    unit: []const u8 = "",
    hard: bool = false,
};

pub const Gds = struct {
    /// Campos que o `.gds` DEVE declarar (gds-spec.md §3).
    pub const required = .{
        "schema", "id", "target", "video", "color", "absent", "limits",
    };

    schema: []const u8 = "",
    id: []const u8 = "",
    target: []const u8 = "",
    video: Video = .{},
    color: Color = .{},
    tiles: ?Tiles = null,
    framebuffer: ?Framebuffer = null,
    raster: ?Raster = null,
    planes: []const Plane = &.{},
    sprites: ?Sprites = null,
    vram: ?Vram = null,
    effects: []const Effect = &.{},
    absent: []const []const u8 = &.{},
    limits: []const GdsLimit = &.{},
};

// ---------------------------------------------------------------------------
// Validacao semantica — ADS
// ---------------------------------------------------------------------------

const is_lower_alnum_underscore = struct {
    fn check(text: []const u8) bool {
        if (text.len == 0) return false;
        for (text) |byte| {
            const ok = (byte >= 'a' and byte <= 'z') or
                (byte >= '0' and byte <= '9') or byte == '_';
            if (!ok) return false;
        }
        return true;
    }
}.check;

/// `vendor.family` ou `vendor.family.variant`, tudo em minusculas.
pub fn validateTargetId(id: []const u8) bool {
    var parts: u8 = 0;
    var start: usize = 0;
    for (id, 0..) |byte, index| {
        if (byte == '.') {
            if (!is_lower_alnum_underscore(id[start..index])) return false;
            parts += 1;
            start = index + 1;
        }
    }
    if (!is_lower_alnum_underscore(id[start..])) return false;
    parts += 1;
    return parts == 2 or parts == 3;
}

pub fn validateAds(ads: *const Ads, file: []const u8, report: *Reporter) void {
    if (!std.mem.eql(u8, ads.schema, "mecha.ads/1")) {
        report.add(file, "schema: esperado \"mecha.ads/1\", encontrado \"{s}\"", .{ads.schema});
    }
    if (!validateTargetId(ads.id)) {
        report.add(file, "id: \"{s}\" nao casa com <vendor>.<family>[.<variant>]", .{ads.id});
    }
    if (ads.cpu.len == 0) {
        report.add(file, "cpu: precisa de ao menos uma entrada", .{});
    }

    for (ads.cpu, 0..) |cpu, index| {
        if (cpu.clock_hz == 0) {
            report.add(file, "cpu[{d}].clock_hz: precisa ser > 0", .{index});
        }
        if (cpu.address_bus_bits < 8) {
            report.add(file, "cpu[{d}].address_bus_bits: minimo 8", .{index});
        }
    }

    // --- regioes de memoria ---
    var allocators: u8 = 0;
    for (ads.memory.regions, 0..) |region, index| {
        if (region.size == 0) {
            report.add(file, "memory.regions[{d}] ({s}): size precisa ser > 0",
                .{ index, region.id });
        }
        if (region.default_allocator) allocators += 1;

        for (ads.memory.regions[index + 1 ..], 0..) |other, offset| {
            const overlap = region.base < other.base + other.size and
                other.base < region.base + region.size;
            if (!overlap) continue;
            const allowed = region.kind == .external_bus or other.kind == .external_bus;
            const flagged = region.allow_overlay or other.allow_overlay;
            if (!allowed and !flagged) {
                report.add(file, "memory.regions: \"{s}\" e \"{s}\" se sobrepoem",
                    .{ region.id, other.id });
            }
            _ = offset;
        }
    }
    if (allocators > 1) {
        report.add(file, "memory.regions: mais de uma regiao com default_allocator", .{});
    }

    // --- pilha ---
    if (ads.regionById(ads.memory.stack.region) == null) {
        report.add(file, "memory.stack.region: \"{s}\" nao existe em memory.regions",
            .{ads.memory.stack.region});
    } else if (!ads.regionById(ads.memory.stack.region).?.writable) {
        report.add(file, "memory.stack.region: \"{s}\" nao e writable",
            .{ads.memory.stack.region});
    }
    if (ads.memory.stack.alignment_bytes == 0) {
        report.add(file, "memory.stack.alignment_bytes: precisa ser > 0", .{});
    }

    // --- heap ---
    if (ads.memory.heap) |heap| {
        if (ads.regionById(heap.region) == null) {
            report.add(file, "memory.heap.region: \"{s}\" nao existe em memory.regions",
                .{heap.region});
        }
    }

    // --- barramento ---
    switch (ads.bus.word_size_bytes) {
        1, 2, 4, 8 => {},
        else => report.add(file, "bus.word_size_bytes: {d} invalido (1|2|4|8)",
            .{ads.bus.word_size_bytes}),
    }

    // --- toolchain ---
    if (!std.mem.eql(u8, ads.toolchain.source_abi, "mecha.abi/1")) {
        report.add(file, "toolchain.source_abi: esperado \"mecha.abi/1\", encontrado \"{s}\"",
            .{ads.toolchain.source_abi});
    }
    if (!std.mem.eql(u8, ads.toolchain.c_standard, "c99")) {
        report.add(file, "toolchain.c_standard: o core exige \"c99\"", .{});
    }
    if (ads.status != .draft and ads.toolchain.toolchain_version_pin == null) {
        report.add(file, "toolchain.toolchain_version_pin: obrigatorio fora de `draft`", .{});
    }
    for (ads.toolchain.flags.compile) |flag| {
        if (hasShellMeta(flag)) {
            report.add(file, "toolchain.flags.compile: \"{s}\" contem metacaractere de shell",
                .{flag});
        }
    }

    // --- boot ---
    if (ads.boot.vector_table) |table| {
        if (ads.regionById(table.region) == null) {
            report.add(file, "boot.vector_table.region: \"{s}\" nao existe", .{table.region});
        }
    }

    // --- artefatos ---
    if (ads.artifacts.len == 0) {
        report.add(file, "artifacts: precisa de ao menos um artefato", .{});
    }
    var has_payload = false;
    for (ads.artifacts) |artifact| {
        if (artifact.kind == .binary or artifact.kind == .elf or artifact.kind == .iso) {
            has_payload = true;
        }
        if (artifact.path.len == 0) {
            report.add(file, "artifacts.{s}.path: vazio", .{artifact.id});
        }
        if (std.mem.indexOf(u8, artifact.path, "..") != null) {
            report.add(file, "artifacts.{s}.path: \"..\" proibido (SECURITY.md)", .{artifact.id});
        }
        if (artifact.pad_to_alignment) |pad| {
            if (pad == 0 or (pad & (pad - 1)) != 0) {
                report.add(file, "artifacts.{s}.pad_to_alignment: {d} nao e potencia de 2",
                    .{ artifact.id, pad });
            }
        }
    }
    if (!has_payload) {
        report.add(file, "artifacts: nenhum artefato executavel (binary/elf/iso)", .{});
    }

    // --- constraints ---
    for (ads.constraints, 0..) |constraint, index| {
        for (ads.constraints[index + 1 ..]) |other| {
            if (std.mem.eql(u8, constraint.id, other.id)) {
                report.add(file, "constraints: id \"{s}\" duplicado", .{constraint.id});
            }
        }
        validateConstraint(ads, constraint, file, report);
    }

    // --- ral ---
    if (ads.ral) |ral| {
        if (ral.module.len == 0) {
            report.add(file, "ral.module: vazio", .{});
        }
        if (ral.sources.len == 0) {
            report.add(file, "ral.sources: vazio", .{});
        }
        for (ral.requires_capabilities) |requirement| {
            if (!capabilities.parseRequirement(requirement).ok) {
                report.add(file, "ral.requires_capabilities: \"{s}\" nao esta no vocabulario (src/build/capabilities.zig)",
                    .{requirement});
            }
        }
        for (ral.provides_capabilities) |capability_id| {
            if (capabilities.find(capability_id) == null) {
                report.add(file, "ral.provides_capabilities: \"{s}\" nao esta no vocabulario",
                    .{capability_id});
            }
        }
    }
}

fn validateConstraint(ads: *const Ads, constraint: Constraint, file: []const u8, report: *Reporter) void {
    switch (constraint.check) {
        .artifact_size_multiple_of => {
            const artifact = constraint.args.artifact orelse {
                report.add(file, "constraints.{s}: args.artifact ausente", .{constraint.id});
                return;
            };
            if (ads.artifactById(artifact) == null) {
                report.add(file, "constraints.{s}: artefato \"{s}\" nao existe",
                    .{ constraint.id, artifact });
            }
            const multiple = constraint.args.multiple_of orelse 0;
            if (multiple == 0) {
                report.add(file, "constraints.{s}: args.multiple_of ausente ou 0",
                    .{constraint.id});
            }
        },
        .region_starts_at, .region_size_equals => {
            const region_id = constraint.args.region orelse {
                report.add(file, "constraints.{s}: args.region ausente", .{constraint.id});
                return;
            };
            const region = ads.regionById(region_id) orelse {
                report.add(file, "constraints.{s}: regiao \"{s}\" nao existe",
                    .{ constraint.id, region_id });
                return;
            };
            if (constraint.check == .region_starts_at) {
                const base = constraint.args.base orelse region.base;
                if (region.base != base) {
                    report.add(file, "constraints.{s}: regiao \"{s}\" esta em 0x{X}, esperado 0x{X}",
                        .{ constraint.id, region_id, region.base, base });
                }
            } else if (constraint.args.size) |size| {
                if (region.size != size) {
                    report.add(file, "constraints.{s}: regiao \"{s}\" tem 0x{X} bytes, esperado 0x{X}",
                        .{ constraint.id, region_id, region.size, size });
                }
            } else if (constraint.args.min_size) |min_size| {
                if (region.size < min_size) {
                    report.add(file, "constraints.{s}: regiao \"{s}\" tem 0x{X} bytes, minimo 0x{X}",
                        .{ constraint.id, region_id, region.size, min_size });
                }
            }
        },
        .declared_in_gds => {
            if (constraint.args.gds_field == null) {
                report.add(file, "constraints.{s}: args.gds_field ausente", .{constraint.id});
            }
        },
        .artifact_size_within_limits => {},
    }
}

fn hasShellMeta(text: []const u8) bool {
    for (text) |byte| {
        switch (byte) {
            ';', '|', '`', '$', '&', '>', '<', '\n', '\r' => return true,
            else => {},
        }
    }
    return false;
}

// ---------------------------------------------------------------------------
// Validacao semantica — GDS
// ---------------------------------------------------------------------------

pub fn validateGds(gds: *const Gds, file: []const u8, report: *Reporter) void {
    if (!std.mem.eql(u8, gds.schema, "mecha.gds/1")) {
        report.add(file, "schema: esperado \"mecha.gds/1\", encontrado \"{s}\"", .{gds.schema});
    }
    if (!validateTargetId(gds.target)) {
        report.add(file, "target: \"{s}\" nao casa com <vendor>.<family>[.<variant>]", .{gds.target});
    }

    if (gds.video.base_resolution.width == 0 or gds.video.base_resolution.height == 0) {
        report.add(file, "video.base_resolution: largura e altura precisam ser > 0", .{});
    }
    if (gds.video.refresh_hz <= 0 or gds.video.refresh_hz > 240) {
        report.add(file, "video.refresh_hz: {d} fora de (0, 240]", .{gds.video.refresh_hz});
    }
    if (gds.video.scanlines_per_frame == 0) {
        report.add(file, "video.scanlines_per_frame: precisa ser > 0", .{});
    }

    // --- paleta ---
    if (gds.color.model == .indexed) {
        const palette = gds.color.palette orelse {
            report.add(file, "color.palette: obrigatorio quando color.model == .indexed", .{});
            return;
        };
        if (palette.entries == 0) {
            report.add(file, "color.palette.entries: precisa ser > 0", .{});
        }
        if (palette.simultaneous > palette.entries) {
            report.add(file, "color.palette.simultaneous: {d} > entries ({d})",
                .{ palette.simultaneous, palette.entries });
        }
    }

    // --- requisitos por pipeline_model ---
    switch (gds.video.pipeline_model) {
        .tile_sprite_scanline => {
            if (gds.tiles == null) {
                report.add(file, "tiles: obrigatorio em pipeline_model tile_sprite_scanline", .{});
            }
            if (gds.planes.len == 0) {
                report.add(file, "planes: obrigatorio em pipeline_model tile_sprite_scanline", .{});
            }
            if (gds.sprites == null) {
                report.add(file, "sprites: obrigatorio em pipeline_model tile_sprite_scanline", .{});
            }
            if (gds.vram == null) {
                report.add(file, "vram: obrigatorio em pipeline_model tile_sprite_scanline", .{});
            }
        },
        .framebuffer_chunky => {
            if (gds.framebuffer == null) {
                report.add(file, "framebuffer: obrigatorio em pipeline_model framebuffer_chunky", .{});
            }
        },
        .rasterizer_fixed, .rasterizer_programmable => {
            if (gds.raster == null) {
                report.add(file, "raster: obrigatorio em pipeline_model rasterizer_*", .{});
            }
        },
    }

    // --- planos: entry_layout soma entry_bits ---
    for (gds.planes) |plane| {
        var sum: u32 = 0;
        for (plane.entry_layout) |field| sum += field.bits;
        if (sum != plane.entry_bits) {
            report.add(file, "planes.{s}.entry_layout: soma {d} bits != entry_bits {d}",
                .{ plane.id, sum, plane.entry_bits });
        }
    }

    // --- sprites ---
    if (gds.sprites) |sprites| {
        if (sprites.max_per_scanline > sprites.max_per_frame and sprites.max_per_frame > 0) {
            report.add(file, "sprites: max_per_scanline ({d}) > max_per_frame ({d})",
                .{ sprites.max_per_scanline, sprites.max_per_frame });
        }
        if (sprites.mode == .hardware_oam and sprites.max_per_scanline == 0) {
            report.add(file, "sprites.max_per_scanline: 0 em hardware_oam (limite real nao declarado)",
                .{});
        }
    }

    // --- vram ---
    if (gds.vram) |vram| {
        for (vram.layout, 0..) |slot, index| {
            if (slot.offset + slot.size > vram.size_bytes) {
                report.add(file, "vram.layout.{s}: 0x{X}+0x{X} excede vram.size_bytes 0x{X}",
                    .{ slot.id, slot.offset, slot.size, vram.size_bytes });
            }
            for (vram.layout[index + 1 ..]) |other| {
                if (std.mem.eql(u8, slot.id, other.id)) {
                    report.add(file, "vram.layout: id \"{s}\" duplicado", .{slot.id});
                }
                const overlap = slot.offset < other.offset + other.size and
                    other.offset < slot.offset + slot.size;
                if (overlap and !slot.allow_overlay and !other.allow_overlay) {
                    report.add(file, "vram.layout: \"{s}\" e \"{s}\" se sobrepoem (usar allow_overlay)",
                        .{ slot.id, other.id });
                }
            }
        }
    }

    // --- effects x absent ---
    if (gds.absent.len == 0) {
        report.add(file, "absent: obrigatorio e nao pode ser vazio (gds-spec 3.8)", .{});
    }
    for (gds.effects) |effect| {
        for (gds.absent) |missing| {
            if (std.mem.eql(u8, missing, @tagName(effect))) {
                report.add(file, "\"{s}\" esta em effects e em absent ao mesmo tempo",
                    .{@tagName(effect)});
            }
        }
    }

    // --- limits ---
    for (gds.limits, 0..) |limit, index| {
        for (gds.limits[index + 1 ..]) |other| {
            if (std.mem.eql(u8, limit.id, other.id)) {
                report.add(file, "limits: id \"{s}\" duplicado", .{limit.id});
            }
        }
    }
}

// ---------------------------------------------------------------------------
// Testes (zig build test)
// ---------------------------------------------------------------------------

test "validateTargetId aceita o formato canonico" {
    try std.testing.expect(validateTargetId("sega.genesis"));
    try std.testing.expect(validateTargetId("nintendo.gba.ags"));
    try std.testing.expectEqual(false, validateTargetId("Genesis"));
    try std.testing.expectEqual(false, validateTargetId("sega"));
    try std.testing.expectEqual(false, validateTargetId("sega..genesis"));
    try std.testing.expectEqual(false, validateTargetId("sega.genesis.extra.more"));
    try std.testing.expectEqual(false, validateTargetId(""));
}

test "Reporter acumula diagnosticos" {
    var report: Reporter = .{};
    try std.testing.expectEqual(false, report.hasErrors());
    report.add("x.ads", "campo {s} invalido", .{"cpu"});
    try std.testing.expect(report.hasErrors());
    try std.testing.expectEqualStrings("campo cpu invalido", report.items[0].text());
}

test "regiao fora dos limites e detectada" {
    const ads = Ads{
        .schema = "mecha.ads/1",
        .id = "test.target",
        .status = .validated,
        .cpu = &.{.{ .id = "main", .core = "test.cpu", .isa_profile = "x", .clock_hz = 1, .address_bus_bits = 16 }},
        .memory = .{
            .regions = &.{
                .{ .id = "a", .base = 0x0000, .size = 0x1000, .writable = true },
                .{ .id = "b", .base = 0x0800, .size = 0x1000, .writable = true },
            },
            .stack = .{ .region = "a", .size = 0x100, .alignment_bytes = 2 },
        },
        .toolchain = .{ .abi = "mecha.t", .source_abi = "mecha.abi/1", .linker = "ld", .linker_script = "l.ld", .startup_source = "s.S", .toolchain_version_pin = "1" },
        .artifacts = &.{.{ .id = "rom", .kind = .binary, .path = "x.bin" }},
    };
    var report: Reporter = .{};
    validateAds(&ads, "t.ads", &report);
    var found = false;
    for (report.items[0..report.count]) |diag| {
        if (std.mem.indexOf(u8, diag.text(), "se sobrepoem") != null) found = true;
    }
    try std.testing.expect(found);
}
