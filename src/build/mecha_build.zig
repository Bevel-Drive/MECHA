// SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0
//! MECHA — raiz do modulo `mecha_build` (host, Zig).
//!
//! Um unico modulo para toda a camada de build. Ferramentas importam `mecha_build` e
//! acessam os submodulos. Isso evita que um arquivo pertenca a dois modulos (erro do
//! build do Zig) e mantem a fronteira explicita: `src/build/**` so e usado por host.
//!
//! Norma: docs/adr/0004-zig-host-only.md, docs/adr/0007-gerar-build-nao-implementar.md
pub const model = @import("model.zig");
pub const capabilities = @import("capabilities.zig");
pub const plan = @import("plan.zig");
pub const resolver = @import("resolver.zig");
pub const schema = @import("emit/schema.zig");
pub const caps = @import("emit/caps.zig");
pub const abi_facts = @import("abi_facts.zig");
pub const abi_report = @import("abi_report.zig");
pub const conformance = @import("conformance.zig");
pub const loader = @import("loader.zig");

test {
    // Os testes de cada submodulo rodam via `zig build test`.
    _ = model;
    _ = capabilities;
    _ = plan;
    _ = resolver;
    _ = schema;
    _ = caps;
    _ = abi_facts;
    _ = abi_report;
    _ = conformance;
    _ = loader;
}
