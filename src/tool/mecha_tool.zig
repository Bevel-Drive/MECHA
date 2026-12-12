// SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0
//! MECHA — raiz do modulo `mecha_tool` (pipeline de assets, host-only).
//!
//! Norma: docs/adr/0007-gerar-build-nao-implementar.md, docs/adr/0008-formatos-e-stack-fechada.md
//!
//! Roda no host, no build. Nada daqui e linkado no jogo: o alvo recebe o `.mts` ja
//! empacotado no formato que o `.gds` declara.
pub const png = @import("png.zig");
pub const quantize = @import("quantize.zig");
pub const tilepack = @import("tilepack.zig");
pub const asset_format = @import("asset_format.zig");

test {
    _ = png;
    _ = quantize;
    _ = tilepack;
    _ = asset_format;
}
