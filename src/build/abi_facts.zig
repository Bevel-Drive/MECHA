// SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0
//! MECHA — fatos de ABI binaria por perfil declarado em `toolchain.abi`.
//!
//! Norma: docs/specs/abi-spec.md §2 e §4, docs/specs/abi-probe.md
//!
//! Por que esta tabela existe: o `.ads` declara o NOME da ABI
//! (`toolchain.abi = "mecha.m68k.bare.big_endian"`), mas nao os numeros dela
//! (alinhamento, varargs). Esses numeros sao fatos da toolchain. Ate o schema ter um
//! bloco `toolchain.abi_facts` (ver docs/issues-backlog.md), eles vivem aqui.
//!
//! Regra de ferro: ABI desconhecida NAO tem default. `forAbi` devolve `null` e o
//! gerador falha com mensagem nomeando o perfil. Default silencioso em ABI e a origem
//! do bug "funciona no host, quebra no hardware".
//!
//! Todo valor aqui e um **default declarado**, nao medido. Quem mede e a sonda de ABI
//! (`tests/conformance/common/mecha_abi_probe.c`). Se a sonda divergir, a sonda vence e
//! esta tabela e corrigida.
const std = @import("std");

pub const Facts = struct {
    /// Alinhamento maximo exigido pelo hardware para acesso de palavra/longa.
    max_align: u16,
    /// Alinhamento da pilha no ponto de chamada. Ver abi-spec R10.
    stack_align: u16,
    /// `long long` utilizavel (tipo + rotinas de software da toolchain).
    has_int64: bool,
    /// Ponteiro de funcao cabe em ponteiro de dados. Ver abi-spec R11.
    function_pointer_is_data_pointer: bool,
    /// Chamada variadica confiavel. Ver abi-spec R9 (o core nao usa de qualquer forma).
    supports_varargs: bool,
};

const Entry = struct {
    abi: []const u8,
    facts: Facts,
};

/// Lista FECHADA. Adicionar alvo exige entrada aqui, no mesmo PR.
const table = [_]Entry{
    // System V x86-64 / AArch64. 16 bytes de alinhamento de pilha e o ABI.
    .{ .abi = "mecha.host.sysv", .facts = .{
        .max_align = 16,
        .stack_align = 16,
        .has_int64 = true,
        .function_pointer_is_data_pointer = true,
        .supports_varargs = true,
    } },
    // ARM EABI bare-metal (ARM7TDMI / GBA). Sem exigencia de alinhamento de 8 bytes.
    .{ .abi = "mecha.arm.bare.eabi", .facts = .{
        .max_align = 4,
        .stack_align = 4,
        .has_int64 = true,
        .function_pointer_is_data_pointer = true,
        .supports_varargs = true,
    } },
    // m68k SysV bare-metal (68000 / Genesis). Acesso de palavra em endereco impar
    // e Address Error: o alinhamento 2 nao e performance, e correcao.
    .{ .abi = "mecha.m68k.bare.big_endian", .facts = .{
        .max_align = 2,
        .stack_align = 2,
        .has_int64 = true,
        .function_pointer_is_data_pointer = true,
        .supports_varargs = true,
    } },
};

pub fn forAbi(abi: []const u8) ?Facts {
    for (table) |entry| {
        if (std.mem.eql(u8, entry.abi, abi)) return entry.facts;
    }
    return null;
}

pub fn knownAbis() []const Entry {
    return &table;
}

test "toda ABI da tabela e unica" {
    for (table, 0..) |entry, index| {
        for (table[index + 1 ..]) |other| {
            try std.testing.expect(!std.mem.eql(u8, entry.abi, other.abi));
        }
    }
}

test "ABI desconhecida nao tem default" {
    try std.testing.expect(forAbi("mecha.nao.existe") == null);
    try std.testing.expect(forAbi("") == null);
    try std.testing.expect(forAbi("mecha.m68k.bare.big_endian") != null);
}
