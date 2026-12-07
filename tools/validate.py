#!/usr/bin/env python3
"""Bootstrap de validacao de schema. Será substituido por `src/build/schema.zig`.

Uso:
    python3 tools/validate.py                  # valida todos os alvos
    python3 tools/validate.py targets/gba      # valida um diretorio de alvo

Codigo de saida: 0 = tudo valido, 1 = ao menos um erro.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import yaml
from jsonschema import Draft202012Validator, FormatChecker

ROOT = Path(__file__).resolve().parent.parent
SCHEMAS = {
    "mecha.ads/1": ROOT / "schemas" / "mecha-ads-1.schema.json",
    "mecha.gds/1": ROOT / "schemas" / "mecha-gds-1.schema.json",
}


def load_schema(path: Path) -> Draft202012Validator:
    return Draft202012Validator(
        json.loads(path.read_text(encoding="utf-8")), format_checker=FormatChecker()
    )


def validate_file(path: Path) -> list[str]:
    try:
        doc = yaml.safe_load(path.read_text(encoding="utf-8"))
    except yaml.YAMLError as exc:
        return [f"{path}: YAML invalido: {exc}"]

    if not isinstance(doc, dict) or "schema" not in doc:
        return [f'{path}: campo "schema" ausente']

    schema_id = doc["schema"]
    if schema_id not in SCHEMAS:
        known = ", ".join(sorted(SCHEMAS))
        return [f'{path}: schema desconhecido "{schema_id}" (conhecidos: {known})']

    validator = load_schema(SCHEMAS[schema_id])
    errors = sorted(validator.iter_errors(doc), key=lambda e: list(e.absolute_path))
    return [
        f"{path}: {_json_path(err.absolute_path)}: {err.message}" for err in errors
    ]


def _json_path(parts) -> str:
    if not parts:
        return "<raiz>"
    out = ""
    for part in parts:
        out += f"[{part}]" if isinstance(part, int) else f".{part}"
    return out.lstrip(".")


def check_capability_vocabulary() -> list[str]:
    """Valida schemas/capability-vocabulary.json (docs/adr/0006)."""
    path = ROOT / "schemas" / "capability-vocabulary.json"
    try:
        vocabulary = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        return [f"{path}: {exc}"]

    errors: list[str] = []
    ids = [c.get("id", "") for c in vocabulary.get("capabilities", [])]
    duplicated = {i for i in ids if ids.count(i) > 1}
    if duplicated:
        errors.append(f"{path}: capabilities duplicadas: {sorted(duplicated)}")

    allowed = {"video", "audio", "input", "runtime", "storage", "math", "host"}
    for capability in vocabulary.get("capabilities", []):
        domain = capability["id"].split(".")[0]
        if domain not in allowed:
            errors.append(f"{path}: dominio invalido '{domain}' em {capability['id']}")
        if not capability.get("test"):
            errors.append(f"{path}: {capability['id']} sem teste de conformidade")

    if not errors:
        print(f"[ OK ] schemas/capability-vocabulary.json ({len(ids)} capabilities)")
    return errors


def main(argv: list[str]) -> int:
    roots = [Path(a) for a in argv[1:]] or [ROOT / "targets"]
    files: list[Path] = []
    for root in roots:
        if root.is_file():
            files.append(root)
            continue
        for name in ("mecha.ads", "mecha.gds"):
            files.extend(sorted(root.rglob(name)))
        files.extend(sorted(root.rglob("*.ads.yaml")))
        files.extend(sorted(root.rglob("*.gds.yaml")))

    if not files:
        print("nenhum .ads/.gds encontrado", file=sys.stderr)
        return 1

    vocabulary_failures = check_capability_vocabulary()
    if vocabulary_failures:
        for err in vocabulary_failures:
            print(f"[FAIL] {err}")

    failures = 0
    for path in files:
        errors = validate_file(path)
        label = path.relative_to(ROOT) if path.is_relative_to(ROOT) else path
        if errors:
            failures += 1
            for err in errors:
                print(f"[FAIL] {err}")
        else:
            print(f"[ OK ] {label}")

    print(f"\n{len(files) - failures}/{len(files)} arquivos validos")
    return 1 if (failures or vocabulary_failures) else 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
