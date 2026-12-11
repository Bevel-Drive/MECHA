// SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0
//! MECHA — modelo e comparacao do relatorio de conformidade.
//!
//! Norma: docs/specs/conformance.md (§3 niveis, §4 relatorio, §6 regras).
//!
//! Duas garantias que justificam este modulo existir:
//!  1. o relatorio tem checksum — transporte corrompido nao passa como sucesso;
//!  2. a comparacao PODE falhar: `expected` diz `pass` e o observado nao e `pass`
//!     significa exit != 0, nunca aviso.
const std = @import("std");
const model = @import("model.zig");

pub const report_version: u8 = 1;

pub const Status = enum { pass, fail, skip, pending };

pub const Observation = struct {
    name: []const u8 = "",
    value: i64 = 0,
};

pub const Case = struct {
    id: []const u8 = "",
    status: Status = .pending,
    /// Obrigatorio quando `status == .skip` (conformance.md §5).
    reason: ?[]const u8 = null,
    observed: []const Observation = &.{},
};

pub const Report = struct {
    report_version: u8 = report_version,
    target: []const u8 = "",
    level: u8 = 1,
    plan_caps_hash: []const u8 = "",
    cases: []const Case = &.{},
    /// Preenchido por `writeZon` e conferido por `verify` no round-trip.
    /// Nao entra no calculo (checksum nao cobre a si mesmo).
    checksum: u32 = 0,
};

/// O que o repositorio DECLARA esperar (`targets/<t>/conform/cases.zon`).
pub const Expectation = struct {
    id: []const u8 = "",
    expect: Status = .pass,
};

pub const Expectations = struct {
    target: []const u8 = "",
    level: u8 = 1,
    cases: []const Expectation = &.{},
};

// ---------------------------------------------------------------------------
// Checksum
// ---------------------------------------------------------------------------

/// FNV-1a 32 sobre o conteudo SEMANTICO (nao sobre os bytes do arquivo).
/// Assim o verificador recalcula a partir do ZON parseado e detecta adulteracao
/// de campo que ainda seria ZON valido.
pub fn checksum(report: *const Report) u32 {
    var hasher = std.hash.Fnv1a_32.init();
    var buffer: [24]u8 = undefined;

    hasher.update(report.target);
    hasher.update("\x1f");
    hasher.update(std.fmt.bufPrint(&buffer, "{d}", .{report.level}) catch "");
    hasher.update("\x1f");
    hasher.update(report.plan_caps_hash);
    hasher.update("\x1f");

    for (report.cases) |case| {
        hasher.update(case.id);
        hasher.update("\x1f");
        hasher.update(@tagName(case.status));
        hasher.update("\x1f");
        if (case.reason) |reason| hasher.update(reason);
        hasher.update("\x1f");
        for (case.observed) |observation| {
            hasher.update(observation.name);
            hasher.update("=");
            hasher.update(std.fmt.bufPrint(&buffer, "{d}", .{observation.value}) catch "");
            hasher.update("\x1f");
        }
    }
    return hasher.final();
}

// ---------------------------------------------------------------------------
// Serializacao ZON
// ---------------------------------------------------------------------------

fn writeString(writer: *std.Io.Writer, text: []const u8) !void {
    try writer.writeByte('"');
    for (text) |byte| {
        switch (byte) {
            '"' => try writer.writeAll("\\\""),
            '\\' => try writer.writeAll("\\\\"),
            '\n' => try writer.writeAll("\\n"),
            '\t' => try writer.writeAll("\\t"),
            else => {
                if (byte < 0x20 or byte > 0x7e) {
                    try writer.print("\\x{X:0>2}", .{byte});
                } else {
                    try writer.writeByte(byte);
                }
            },
        }
    }
    try writer.writeByte('"');
}

pub fn writeZon(writer: *std.Io.Writer, report: *const Report) !void {
    try writer.writeAll("// Gerado por `zig build conform`. Nao edite: fonte da verdade e o alvo.\n");
    try writer.print(".{{\n    .report_version = {d},\n    .target = ", .{report.report_version});
    try writeString(writer, report.target);
    try writer.print(",\n    .level = {d},\n    .plan_caps_hash = ", .{report.level});
    try writeString(writer, report.plan_caps_hash);
    try writer.writeAll(",\n    .cases = .{\n");
    for (report.cases) |case| {
        try writer.writeAll("        .{ .id = ");
        try writeString(writer, case.id);
        try writer.print(", .status = .{s}", .{@tagName(case.status)});
        if (case.reason) |reason| {
            try writer.writeAll(", .reason = ");
            try writeString(writer, reason);
        }
        if (case.observed.len > 0) {
            try writer.writeAll(", .observed = .{");
            for (case.observed, 0..) |observation, index| {
                if (index != 0) try writer.writeAll(",");
                try writer.writeAll(" .{ .name = ");
                try writeString(writer, observation.name);
                try writer.print(", .value = {d} }}", .{observation.value});
            }
            try writer.writeAll(" }");
        }
        try writer.writeAll(" },\n");
    }
    try writer.writeAll("    },\n");
    try writer.print("    .checksum = {d},\n}}\n", .{checksum(report)});
}

// ---------------------------------------------------------------------------
// Comparacao
// ---------------------------------------------------------------------------

pub const Outcome = struct {
    failures: u32 = 0,
    notices: u32 = 0,
    checked: u32 = 0,

    pub fn ok(self: Outcome) bool {
        return self.failures == 0;
    }
};

fn findCase(report: *const Report, id: []const u8) ?*const Case {
    for (report.cases) |*case| {
        if (std.mem.eql(u8, case.id, id)) return case;
    }
    return null;
}

/// Regras de conformance.md §6:
///  - `expected` diz pass e o observado nao e pass ⇒ falha;
///  - caso observado ausente em `expected` ⇒ aviso (nunca vira pass sozinho);
///  - `skip` sem motivo ⇒ falha estrutural.
pub fn compare(
    observed: *const Report,
    expected: *const Expectations,
    file: []const u8,
    report: *model.Reporter,
) Outcome {
    var outcome: Outcome = .{};

    for (observed.cases) |case| {
        if (case.status == .skip and case.reason == null) {
            outcome.failures += 1;
            report.add(file, "caso \"{s}\": status skip exige reason", .{case.id});
        }
    }

    for (expected.cases) |expectation| {
        outcome.checked += 1;
        const case = findCase(observed, expectation.id) orelse {
            if (expectation.expect == .pass) {
                outcome.failures += 1;
                report.add(file, "caso \"{s}\": declarado como pass, mas nao foi produzido",
                    .{expectation.id});
            } else {
                outcome.notices += 1;
            }
            continue;
        };

        if (case.status == expectation.expect) continue;

        switch (expectation.expect) {
            .pass => {
                outcome.failures += 1;
                report.add(file, "caso \"{s}\": esperado pass, observado {s}{s}{s}",
                    .{
                        expectation.id,
                        @tagName(case.status),
                        if (case.reason != null) " — " else "",
                        case.reason orelse "",
                    });
            },
            .pending => {
                if (case.status == .pass or case.status == .skip) {
                    outcome.notices += 1;
                } else {
                    outcome.failures += 1;
                    report.add(file, "caso \"{s}\": esperado pending, observado {s}{s}{s}",
                        .{
                            expectation.id,
                            @tagName(case.status),
                            if (case.reason != null) " — " else "",
                            case.reason orelse "",
                        });
                }
            },
            .fail, .skip => {
                outcome.failures += 1;
                report.add(file, "caso \"{s}\": esperado {s}, observado {s}",
                    .{ expectation.id, @tagName(expectation.expect), @tagName(case.status) });
            },
        }
    }

    for (observed.cases) |case| {
        var declared = false;
        for (expected.cases) |expectation| {
            if (std.mem.eql(u8, expectation.id, case.id)) declared = true;
        }
        if (!declared) outcome.notices += 1;
    }

    if (!std.mem.eql(u8, expected.target, observed.target)) {
        outcome.failures += 1;
        report.add(file, "target: \"{s}\" no relatorio, \"{s}\" no esperado",
            .{ observed.target, expected.target });
    }
    if (expected.level != observed.level) {
        outcome.failures += 1;
        report.add(file, "level: {d} no relatorio, {d} no esperado",
            .{ observed.level, expected.level });
    }

    return outcome;
}

pub fn hasCase(report: *const Report, id: []const u8) bool {
    return findCase(report, id) != null;
}

// ---------------------------------------------------------------------------
// Testes
// ---------------------------------------------------------------------------

test "checksum muda quando um campo muda" {
    const a = Report{
        .target = "t.a",
        .plan_caps_hash = "abc",
        .cases = &.{.{ .id = "x", .status = .pass }},
    };
    const b = Report{
        .target = "t.a",
        .plan_caps_hash = "abc",
        .cases = &.{.{ .id = "x", .status = .fail }},
    };
    try std.testing.expect(checksum(&a) != checksum(&b));
}

test "checksum e deterministico" {
    const report = Report{
        .target = "t.a",
        .plan_caps_hash = "abc",
        .cases = &.{
            .{ .id = "x", .status = .pass },
            .{ .id = "y", .status = .pending, .reason = "sem emulador" },
        },
    };
    try std.testing.expectEqual(checksum(&report), checksum(&report));
}

test "esperado pass com observado pending falha" {
    const observed = Report{
        .target = "t.a",
        .cases = &.{.{ .id = "x", .status = .pending, .reason = "sem emulador" }},
    };
    const expected = Expectations{
        .target = "t.a",
        .cases = &.{.{ .id = "x", .expect = .pass }},
    };
    var reporter: model.Reporter = .{};
    const outcome = compare(&observed, &expected, "cases.zon", &reporter);
    try std.testing.expect(!outcome.ok());
    try std.testing.expectEqual(@as(u32, 1), outcome.failures);
}

test "caso declarado e nao produzido falha" {
    const observed = Report{ .target = "t.a", .cases = &.{} };
    const expected = Expectations{
        .target = "t.a",
        .cases = &.{.{ .id = "sumiu", .expect = .pass }},
    };
    var reporter: model.Reporter = .{};
    const outcome = compare(&observed, &expected, "cases.zon", &reporter);
    try std.testing.expectEqual(@as(u32, 1), outcome.failures);
}

test "skip sem motivo e falha estrutural" {
    const observed = Report{
        .target = "t.a",
        .cases = &.{.{ .id = "x", .status = .skip }},
    };
    const expected = Expectations{
        .target = "t.a",
        .cases = &.{.{ .id = "x", .expect = .skip }},
    };
    var reporter: model.Reporter = .{};
    const outcome = compare(&observed, &expected, "cases.zon", &reporter);
    try std.testing.expectEqual(@as(u32, 1), outcome.failures);
}

test "esperado pending com observado pass e aviso, nao falha" {
    const observed = Report{
        .target = "t.a",
        .cases = &.{.{ .id = "x", .status = .pass }},
    };
    const expected = Expectations{
        .target = "t.a",
        .cases = &.{.{ .id = "x", .expect = .pending }},
    };
    var reporter: model.Reporter = .{};
    const outcome = compare(&observed, &expected, "cases.zon", &reporter);
    try std.testing.expect(outcome.ok());
    try std.testing.expectEqual(@as(u32, 1), outcome.notices);
}

test "adulterar um campo invalida o checksum gravado" {
    const allocator = std.testing.allocator;
    var buffer: std.Io.Writer.Allocating = .init(allocator);
    defer buffer.deinit();

    const report = Report{
        .target = "t.a",
        .plan_caps_hash = "abc",
        .cases = &.{.{ .id = "x", .status = .pass }},
    };
    try writeZon(&buffer.writer, &report);

    var arena_state: std.heap.ArenaAllocator = .init(allocator);
    defer arena_state.deinit();
    const source = try arena_state.allocator().allocSentinel(u8, buffer.written().len, 0);
    @memcpy(source, buffer.written());

    var diagnostics: std.zon.parse.Diagnostics = undefined;
    const parsed = try std.zon.parse.fromSlice(Report, .{
        .gpa = allocator,
        .arena = arena_state.allocator(),
        .source = source,
        .diagnostics = &diagnostics,
    });

    // Integro: o checksum gravado e reproduzivel a partir do conteudo.
    try std.testing.expectEqual(checksum(&parsed), parsed.checksum);

    // Adulterado e ainda ZON valido: status trocado, checksum antigo.
    const tampered = Report{
        .target = parsed.target,
        .level = parsed.level,
        .plan_caps_hash = parsed.plan_caps_hash,
        .cases = &.{.{ .id = "x", .status = .fail }},
        .checksum = parsed.checksum,
    };
    try std.testing.expect(checksum(&tampered) != tampered.checksum);
}
