#!/usr/bin/env python3
"""Compara um relatorio binario da sonda de ABI com expected.json.

Uso:
    python3 tools/conform_compare.py <report.bin> <expected.json>

Norma: docs/specs/abi-probe.md §4.

Codigo de saida: 0 = conforme, 1 = divergencia, 2 = relatorio ilegivel.
"""
from __future__ import annotations

import json
import struct
import sys
from pathlib import Path

MAGIC = 0x4D454348
REPORT_BYTES = 40

# (nome, formato struct, offset) — ordem identica a struct mecha_abi_report
LAYOUT: list[tuple[str, str, int]] = [
    ("magic", "I", 0),
    ("report_version", "H", 4),
    ("probe_flags", "H", 6),
    ("target_id_hash", "I", 8),
    ("char_bits", "B", 12),
    ("short_bytes", "B", 13),
    ("int_bytes", "B", 14),
    ("long_bytes", "B", 15),
    ("long_long_bytes", "B", 16),
    ("ptr_bytes", "B", 17),
    ("size_t_bytes", "B", 18),
    ("mecha_size_t_bytes", "B", 19),
    ("max_align", "B", 20),
    ("fn_ptr_bytes", "B", 21),
    ("endian_little", "B", 22),
    ("has_fpu", "B", 23),
    ("sizeof_sprite_cmd", "H", 24),
    ("offsetof_sprite_cmd_priority", "H", 26),
    ("sizeof_probe_vec2", "H", 28),
    ("offsetof_probe_vec2_y", "H", 30),
    ("by_value_call_result", "I", 32),
    ("checksum", "I", 36),
]


def detect_endian(raw: bytes) -> str:
    """Deduz a ordem de bytes lendo o magic nos dois sentidos.

    O proprio campo `endian_little` do relatorio nao pode ser usado para isso:
    ele e o dado que queremos ler.
    """
    little = struct.unpack_from("<I", raw, 0)[0]
    big = struct.unpack_from(">I", raw, 0)[0]
    if little == MAGIC:
        return "<"
    if big == MAGIC:
        return ">"
    raise ValueError(
        f"magic nao reconhecido (LE=0x{little:08X}, BE=0x{big:08X}, esperado 0x{MAGIC:08X})"
    )


def parse_report(raw: bytes) -> dict[str, int]:
    if len(raw) < REPORT_BYTES:
        raise ValueError(f"relatorio truncado: {len(raw)} bytes, esperado {REPORT_BYTES}")
    order = detect_endian(raw)
    return {name: struct.unpack_from(order + fmt, raw, offset)[0]
            for name, fmt, offset in LAYOUT}


def check_checksum(report: dict[str, int], raw: bytes) -> bool:
    expected = sum(raw[: REPORT_BYTES - 4]) & 0xFFFFFFFF
    return expected == report["checksum"]


def main(argv: list[str]) -> int:
    if len(argv) != 3:
        print(__doc__, file=sys.stderr)
        return 2

    report_path = Path(argv[1])
    expected_path = Path(argv[2])

    try:
        raw = report_path.read_bytes()
        report = parse_report(raw)
    except (OSError, ValueError) as exc:
        print(f"ERRO: {report_path}: {exc}", file=sys.stderr)
        return 2

    expected = json.loads(expected_path.read_text(encoding="utf-8"))

    print(f"alvo: {expected['target']}   relatorio: {report_path}")
    print(f"endian do relatorio: {'little' if report['endian_little'] else 'big'}")
    print(f"checksum: {'ok' if check_checksum(report, raw) else 'INVALIDO'}\n")

    failures = 0
    for name, want in expected["fields"].items():
        if name not in report:
            print(f"  ?  {name}: ausente no relatorio")
            failures += 1
            continue

        got = report[name]
        if isinstance(want, dict) and "any_of" in want:
            if got in want["any_of"]:
                print(f"  ok {name}: {got} (aceito: {want['any_of']})")
            else:
                print(f"  FAIL {name}: {got} fora de {want['any_of']}")
                failures += 1
        elif got == want:
            print(f"  ok {name}: {got}")
        else:
            print(f"  FAIL {name}: {got}, esperado {want}")
            failures += 1

    if not check_checksum(report, raw):
        print("\nFAIL: checksum nao confere — o transporte corrompeu o relatorio")
        failures += 1

    if failures:
        print(f"\n{failures} divergencia(s). O .ads deste alvo esta INCORRETO ou a")
        print("toolchain mudou de ABI. Ver docs/specs/abi-probe.md §7 (o que fazer).")
        return 1

    print("\nconforme: o hardware/toolchain faz o que o .ads declara")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
