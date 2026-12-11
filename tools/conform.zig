// SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0
//! MECHA — `mecha conform`: roda a suite de conformidade de um alvo e compara com o
//! que o repositorio declara esperar.
//!
//! Uso:
//!   mecha-conform [target-id] [--level 1]
//!
//! Saida: build/<family>/conform/report.zon
//! Exit:  0 conforme · 1 divergencia · 2 alvo inexistente / nivel nao suportado
//!
//! Norma: docs/specs/conformance.md
//!
//! Regimes (conformance.md §4):
//!   native    — consome artefatos produzidos no host (hoje: abi_report.bin)
//!   emulator  — nao implementado; sem emulador, todo caso fica `pending` e o alvo
//!               NAO pode ser `certified`
//!
//! O runner nao executa binarios de alvo: ele CONSOME o que a sonda produziu. Produzir
//! e responsabilidade da sonda (`tests/conformance/`), o que mantem o runner
//! deterministico e sem dependencia de emulador.
const std = @import("std");
const mecha = @import("mecha_build");
const model = mecha.model;
const loader = mecha.loader;
const resolver = mecha.resolver;
const conformance = mecha.conformance;
const abi = mecha.abi_report;

fn readAll(allocator: std.mem.Allocator, io: std.Io, path: []const u8) ![]u8 {
    return std.Io.Dir.cwd().readFileAlloc(io, path, allocator, .limited(1 << 20));
}

fn parseZon(
    comptime T: type,
    allocator: std.mem.Allocator,
    arena: std.mem.Allocator,
    io: std.Io,
    path: []const u8,
) !T {
    const bytes = try readAll(allocator, io, path);
    defer allocator.free(bytes);
    const source = try arena.allocSentinel(u8, bytes.len, 0);
    @memcpy(source, bytes);

    var diagnostics: std.zon.parse.Diagnostics = undefined;
    return std.zon.parse.fromSlice(T, .{
        .gpa = allocator,
        .arena = arena,
        .source = source,
        .diagnostics = &diagnostics,
    }) catch |err| switch (err) {
        error.OutOfMemory => return error.OutOfMemory,
        error.ParseZon => {
            diagnostics.log(path);
            return error.ParseZon;
        },
    };
}

/// Caso `abi_probe_report`: consome o relatorio binario da sonda, se existir.
fn abiProbeCase(
    allocator: std.mem.Allocator,
    arena: std.mem.Allocator,
    io: std.Io,
    family: []const u8,
) !conformance.Case {
    const report_path = try std.fmt.allocPrint(arena, "build/{s}/conform/abi_report.bin", .{family});
    const expected_path = try std.fmt.allocPrint(arena, "targets/{s}/conform/expected.zon", .{family});

    const raw = readAll(allocator, io, report_path) catch |read_error| switch (read_error) {
        error.FileNotFound => return .{
            .id = "abi_probe_report",
            .status = .pending,
            .reason = "abi_report.bin ausente: rode o passo da sonda antes do runner",
        },
        else => return .{
            .id = "abi_probe_report",
            .status = .pending,
            .reason = try std.fmt.allocPrint(arena, "erro lendo abi_report.bin: {s}", .{@errorName(read_error)}),
        },
    };
    defer allocator.free(raw);

    const parsed = abi.parse(raw) catch |parse_error| return .{
        .id = "abi_probe_report",
        .status = .fail,
        .reason = try std.fmt.allocPrint(arena, "relatorio ilegivel: {s}", .{@errorName(parse_error)}),
    };

    const expected = parseZon(abi.Expected, allocator, arena, io, expected_path) catch return .{
        .id = "abi_probe_report",
        .status = .pending,
        .reason = try std.fmt.allocPrint(arena, "expected.zon ilegivel: {s}", .{family}),
    };

    var mismatch_report: model.Reporter = .{};
    const checked = abi.compare(parsed, expected, expected_path, &mismatch_report);

    // `observations` e o motivo precisam VIVER na arena: o caso sobrevive a esta
    // funcao e um slice para um temporario local viraria ponteiro pendurado.
    const observations = try arena.alloc(conformance.Observation, 1);
    observations[0] = .{ .name = "fields_checked", .value = @intCast(checked) };

    if (mismatch_report.hasErrors()) {
        return .{
            .id = "abi_probe_report",
            .status = .fail,
            .reason = try arena.dupe(u8, mismatch_report.items[0].text()),
            .observed = observations,
        };
    }
    return .{
        .id = "abi_probe_report",
        .status = .pass,
        .observed = observations,
    };
}

fn runOne(
    allocator: std.mem.Allocator,
    io: std.Io,
    out: *std.Io.Writer,
    err: *std.Io.Writer,
    family: []const u8,
    level: u8,
) !bool {
    var arena_state: std.heap.ArenaAllocator = .init(allocator);
    defer arena_state.deinit();
    const arena = arena_state.allocator();

    const target = loader.loadTarget(allocator, arena, io, family) catch |load_error| {
        try err.print("erro: {s}: {s}\n", .{ family, @errorName(load_error) });
        return false;
    };

    // --- caso 1: declaracao valida ---
    var declaration_report: model.Reporter = .{};
    loader.validate(&target, &declaration_report);

    var cases_buffer: [8]conformance.Case = undefined;
    var case_count: usize = 0;

    cases_buffer[case_count] = if (declaration_report.hasErrors())
        .{
            .id = "declaration_valid",
            .status = .fail,
            .reason = declaration_report.items[0].text(),
        }
    else
        .{ .id = "declaration_valid", .status = .pass };
    case_count += 1;

    // --- caso 2: sonda de ABI ---
    cases_buffer[case_count] = try abiProbeCase(allocator, arena, io, family);
    case_count += 1;

    const caps_hash = try resolver.capsHash(arena, target.ads_bytes, target.gds_bytes);

    var report = conformance.Report{
        .target = target.ads.id,
        .level = level,
        .plan_caps_hash = caps_hash,
        .cases = cases_buffer[0..case_count],
    };

    // --- round-trip: serializa, parseia de volta, confere o checksum ---
    var buffer: std.Io.Writer.Allocating = .init(allocator);
    defer buffer.deinit();
    try conformance.writeZon(&buffer.writer, &report);

    var integrity_ok = false;
    var roundtrip_arena: std.heap.ArenaAllocator = .init(allocator);
    defer roundtrip_arena.deinit();
    {
        const source = try roundtrip_arena.allocator().allocSentinel(u8, buffer.written().len, 0);
        @memcpy(source, buffer.written());
        var diagnostics: std.zon.parse.Diagnostics = undefined;
        if (std.zon.parse.fromSlice(conformance.Report, .{
            .gpa = allocator,
            .arena = roundtrip_arena.allocator(),
            .source = source,
            .diagnostics = &diagnostics,
        })) |parsed| {
            // Integridade = o conteudo parseado bate com o checksum que esta no arquivo.
            // Detecta adulteracao de campo que continue sendo ZON valido.
            integrity_ok = conformance.checksum(&parsed) == parsed.checksum;
        } else |_| {}
    }

    cases_buffer[case_count] = if (integrity_ok)
        .{ .id = "report_integrity", .status = .pass }
    else
        .{ .id = "report_integrity", .status = .fail, .reason = "round-trip do relatorio nao preserva o checksum" };
    case_count += 1;
    report.cases = cases_buffer[0..case_count];

    // --- grava ---
    const directory = try std.fmt.allocPrint(arena, "build/{s}/conform", .{family});
    try std.Io.Dir.cwd().createDirPath(io, directory);
    const path = try std.fmt.allocPrint(arena, "{s}/report.zon", .{directory});

    var final_buffer: std.Io.Writer.Allocating = .init(allocator);
    defer final_buffer.deinit();
    try conformance.writeZon(&final_buffer.writer, &report);

    const file = try std.Io.Dir.cwd().createFile(io, path, .{});
    defer file.close(io);
    var file_buffer: [16384]u8 = undefined;
    var writer = file.writer(io, &file_buffer);
    try writer.interface.writeAll(final_buffer.written());
    try writer.interface.flush();

    // --- compara com o declarado ---
    var outcome = conformance.Outcome{};
    const cases_path = try std.fmt.allocPrint(arena, "targets/{s}/conform/cases.zon", .{family});
    var compare_report: model.Reporter = .{};
    if (parseZon(conformance.Expectations, allocator, arena, io, cases_path)) |expected| {
        outcome = conformance.compare(&report, &expected, cases_path, &compare_report);
    } else |_| {
        try err.print("[{s}] sem {s}: relatorio gerado, nada comparado\n", .{ family, cases_path });
    }

    for (report.cases) |case| {
        try out.print("[{s}] {s:<22} {s}{s}{s}\n", .{
            family,
            case.id,
            @tagName(case.status),
            if (case.reason != null) " — " else "",
            case.reason orelse "",
        });
    }
    for (compare_report.items[0..compare_report.count]) |diag| {
        try err.print("DIVERGENCIA {s}: {s}\n", .{ diag.file(), diag.text() });
    }
    if (outcome.notices > 0) {
        try out.print("[{s}] {d} aviso(s) de comparacao\n", .{ family, outcome.notices });
    }
    try out.print("[{s}] relatorio: {s}\n\n", .{ family, path });

    return outcome.ok();
}

pub fn main(init: std.process.Init) !u8 {
    const allocator = init.gpa;

    var threaded: std.Io.Threaded = .init(allocator, .{});
    defer threaded.deinit();
    const io = threaded.io();

    var out_buffer: [8192]u8 = undefined;
    var out_file = std.Io.File.stdout().writer(io, &out_buffer);
    const out = &out_file.interface;

    var err_buffer: [4096]u8 = undefined;
    var err_file = std.Io.File.stderr().writer(io, &err_buffer);
    const err = &err_file.interface;

    var argument_iterator = std.process.Args.Iterator.init(init.minimal.args);
    defer argument_iterator.deinit();
    _ = argument_iterator.next(); // argv[0]

    var target_id: ?[]const u8 = null;
    var level: u8 = 1;
    while (argument_iterator.next()) |argument| {
        if (std.mem.eql(u8, argument, "--level")) {
            const value = argument_iterator.next() orelse {
                try err.print("erro: --level exige um valor\n", .{});
                try err.flush();
                return 2;
            };
            level = std.fmt.parseInt(u8, value, 10) catch {
                try err.print("erro: --level invalido: {s}\n", .{value});
                try err.flush();
                return 2;
            };
        } else {
            target_id = argument;
        }
    }

    if (level != 1) {
        // Nivel 2 exige emulador (conformance.md §4). Nao fingir que rodou.
        try err.print(
            "erro: nivel {d} nao implementado. Nivel 2 exige emulador configurado\n" ++
                "(docs/specs/conformance.md §4); hoje so o nivel 1 roda.\n",
            .{level},
        );
        try err.flush();
        return 2;
    }

    var arena_state: std.heap.ArenaAllocator = .init(allocator);
    defer arena_state.deinit();
    const arena = arena_state.allocator();

    var failed: u32 = 0;
    if (target_id) |id| {
        if (!try runOne(allocator, io, out, err, resolver.familyOf(id), level)) failed += 1;
    } else {
        var targets_dir = std.Io.Dir.cwd().openDir(io, "targets", .{ .iterate = true }) catch {
            try err.print("erro: diretorio `targets` nao encontrado\n", .{});
            try err.flush();
            return 2;
        };
        defer targets_dir.close(io);

        var entries = targets_dir.iterate();
        while (try entries.next(io)) |entry| {
            if (entry.kind != .directory) continue;
            const name = try arena.dupe(u8, entry.name);
            if (!try runOne(allocator, io, out, err, name, level)) failed += 1;
        }
    }

    try out.flush();
    try err.flush();

    if (failed > 0) {
        try err.print("{d} alvo(s) fora de conformidade\n", .{failed});
        return 1;
    }
    return 0;
}
