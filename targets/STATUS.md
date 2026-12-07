# Status dos alvos

> **Gerado** por `mecha targets --status`. Enquanto o comando não existe, esta tabela é
> mantida à mão e deve ser atualizada no mesmo PR que muda o estado de um alvo.

Estados: `draft` → `validated` → `bootable` → `playable` → `certified`
(definição em `docs/02-arquitetura.md` §6).

| Alvo | CPU | `pipeline_model` | `.ads` | `.gds` | Sonda ABI | RAL | Estado |
|---|---|---|---|---|---|---|---|
| `mecha.host` | x86-64 / ARM64 | `rasterizer_programmable` | ✅ | ✅ | ✅ 17/17 | ❌ | `validated` |
| `nintendo.gba` | ARM7TDMI | `tile_sprite_scanline` | ✅ | ✅ | ⚠️ compila, não roda | ❌ | `validated` |
| `sega.genesis` | 68000 + Z80 | `tile_sprite_scanline` | ✅ | ✅ | ⚠️ escrito, não compilado | ❌ | `validated` |

**Sonda de ABI** é o único critério que separa `validated` de `bootable` de forma honesta:
sem ela, um `.ads` é uma promessa não verificada (`docs/specs/abi-probe.md`).

## Backlog de alvos (não criados)

| Alvo | CPU | Bloqueio |
|---|---|---|
| `nintendo.nes` | Ricoh 2A03 (6502) | nenhum — próximo da fila (cc65) |
| `sony.playstation` | R3000A | nenhum — PSn00bSDK |
| `sega.mastersystem` | Z80 | nenhum — SDCC |
| `sega.dreamcast` | SH-4 | nenhum — KOS |
| `nintendo.n64` | R4300i | nenhum — libdragon |
| `nintendo.snes` | 65816 | **toolchain C instável** (816-tcc) |
| `atari.vcs` | 6507 | **sem toolchain C**; 128 B de RAM; requer ASM |

## Histórico de promoções

| Data | Alvo | De → Para | PR |
|---|---|---|---|
| — | — | — | — |
