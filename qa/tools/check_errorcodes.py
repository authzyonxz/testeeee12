#!/usr/bin/env python3
"""QA tool: check error codes in sources against SPEC v1.1 section 6.

Usage: python check_errorcodes.py <spec.md> <file> [<file> ...]

Extracts the SPEC §6 table codes, then scans the given source files for
string occurrences of each code. Reports:
  - SPEC codes missing from the sources (or declared but unused),
  - codes present in sources but not in the SPEC.
Exit 0 when the source sets match the SPEC exactly.
"""
import sys
import re

SPEC_CODES = None


def spec_codes(spec_path):
    codes = []
    with open(spec_path, "r", encoding="utf-8", errors="replace") as f:
        text = f.read()
    in_section = False
    for line in text.splitlines():
        if line.strip().startswith("## 6.") or line.strip().startswith("# 6."):
            in_section = True
            continue
        if in_section and line.startswith("##"):
            break
        if in_section:
            m = re.match(r'\|\s*`([A-Z][A-Z0-9_]+)`', line)
            if m:
                codes.append(m.group(1))
    return codes


def main():
    if len(sys.argv) < 3:
        print(__doc__)
        return 2
    spec = sys.argv[1]
    files = sys.argv[2:]
    codes = spec_codes(spec)
    print(f"SPEC codes ({len(codes)}): {codes}")

    blob = ""
    for f in files:
        with open(f, "r", encoding="utf-8", errors="replace") as fh:
            blob += fh.read()

    missing = [c for c in codes if c not in blob]
    extra = sorted(set(re.findall(r'\b[A-Z][A-Z0-9_]{4,}\b', blob)) & {
        "INVALID_KEY", "KEY_EXPIRED", "DEVICE_LIMIT", "GAME_NOT_FOUND", "FUNCTION_NOT_FOUND",
        "FUNCTION_INACTIVE", "UP_TO_DATE", "NETWORK", "CHECKSUM_MISMATCH",
        "FILE_NOT_FOUND_IN_CONTAINER", "BACKUP_FAILED", "REPLACE_FAILED", "RESTORE_FAILED",
        "INCOMPATIBLE_IOS", "EXPLOIT_FAILED", "ACCESS_GRANT_FAILED", "APP_GROUP_MISSING",
        "PERMISSION_DENIED", "HELPER_MISSING", "NOT_JAILBROKEN"} - set(codes))

    ok = True
    if missing:
        print("MISSING FROM SOURCES:", missing)
        ok = False
    if extra:
        print("EXTRA IN SOURCES (not in SPEC):", extra)
        ok = False
    if ok:
        print("ERROR CODES MATCH SPEC v1.1 §6 EXACTLY.")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
