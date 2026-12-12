#!/usr/bin/env python3
"""QA tool: parse and validate .strings localization files (Apple text or binary plist).

Usage: python validate_strings.py <dir-with-strings> <keys-file-or-dir>...
  - Parses every .strings file under the first argument (recursively).
  - For the "canonical" set of keys (from a design keys file or the pt-BR file),
    reports missing/extra keys per language file.
  - Fails (exit 1) on parse errors, duplicate keys, or missing keys.

Also runnable with a single file as argument (parse-only mode).
"""
import sys
import os
import re
import plistlib

TEXT_ENTRY = re.compile(
    r'^\s*"((?:[^"\\]|\\.)*)"\s*=\s*"((?:[^"\\]|\\.)*)"\s*;\s*(?://.*)?$'
)


def parse_text_strings(path):
    keys = {}
    order = []
    with open(path, "r", encoding="utf-8", errors="replace") as f:
        for lineno, raw in enumerate(f, 1):
            line = raw.rstrip("\n")
            stripped = line.strip()
            if not stripped or stripped.startswith("//") or stripped.startswith("/*"):
                continue
            if stripped.startswith('"'):
                m = TEXT_ENTRY.match(line)
                if not m:
                    raise ValueError(f"{path}:{lineno}: unparseable entry: {line!r}")
                key = m.group(1)
                val = m.group(2)
                if key in keys:
                    raise ValueError(f"{path}:{lineno}: duplicate key {key!r}")
                keys[key] = val
                order.append(key)
            elif stripped.startswith("*/"):
                continue
            else:
                raise ValueError(f"{path}:{lineno}: unparseable line: {line!r}")
    return keys, order


def parse_binary_strings(path):
    with open(path, "rb") as f:
        data = plistlib.load(f)
    if not isinstance(data, dict):
        raise ValueError(f"{path}: binary plist root is not a dict")
    keys = {str(k): str(v) for k, v in data.items()}
    return keys, list(keys)


def parse_strings(path):
    with open(path, "rb") as f:
        head = f.read(8)
    if head.startswith(b"bplist"):
        return parse_binary_strings(path)
    return parse_text_strings(path)


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    target = sys.argv[1]
    files = []
    if os.path.isfile(target):
        files.append(target)
    else:
        for root, _dirs, names in os.walk(target):
            for n in sorted(names):
                if n.endswith(".strings"):
                    files.append(os.path.join(root, n))
    if not files:
        print(f"NO .strings FILES under {target}")
        return 1

    parsed = {}
    ok = True
    for p in files:
        try:
            keys, order = parse_strings(p)
            parsed[p] = (keys, order)
            print(f"OK   {p}  ({len(keys)} keys)")
        except Exception as e:
            print(f"FAIL {p}  {e}")
            ok = False

    if not ok:
        return 1

    # Canonical keys: pt-BR file if present, else union, else design keys file.
    canonical = None
    for p, (keys, _order) in parsed.items():
        if os.path.basename(os.path.dirname(p)).lower() in ("pt-br", "pt_br", "pt") or "pt-br" in p.lower() or "pt_br" in p.lower():
            canonical = set(keys)
            print(f"CANNONICAL = {p}")
            break
    if canonical is None and len(parsed) == 1:
        canonical = set(next(iter(parsed.values()))[0])
    if canonical is None:
        canonical = set()
        for keys, _ in parsed.values():
            canonical |= set(keys)

    # Extra canonical keys from a design keys file (arg 2), if provided.
    design_keys = set()
    if len(sys.argv) > 2:
        kp = sys.argv[2]
        if os.path.isfile(kp):
            with open(kp, "r", encoding="utf-8", errors="replace") as f:
                text = f.read()
            # Extract quoted keys (lines like "key" = "..." or | `key` | or - key)
            for m in re.finditer(r'"((?:[^"\\]|\\.)*)"', text):
                design_keys.add(m.group(1))
            for m in re.finditer(r'`([A-Za-z0-9_.\-]+)`', text):
                design_keys.add(m.group(1))
            print(f"DESIGN KEYS FILE: {kp} ({len(design_keys)} quoted keys)")
    if design_keys:
        canonical |= design_keys

    for p, (keys, _order) in sorted(parsed.items()):
        missing = sorted(canonical - set(keys))
        extra = sorted(set(keys) - canonical)
        if missing or extra:
            ok = False
            print(f"DIFF {p}: missing={missing} extra={extra}")
    if ok:
        print("ALL .strings files valid and key-complete vs canonical set.")
    else:
        print("KEY MISMATCHES FOUND (see DIFF lines).")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
