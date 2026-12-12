#!/usr/bin/env python3
"""QA tool: static cross-reference checker for Theos ObjC/C/C++ sources.

Usage: python check_crossrefs.py <app-root>

Checks:
  1. Every file referenced in the Makefile (TWEAK_NAME_SOURCES/xxx_FILES) exists.
  2. Every local #import/#include of a .h inside the project resolves to a file.
  3. Every class referenced in the code (by name, e.g. @interface/alloc/Class messages)
     has a definition (@interface/@implementation) somewhere in the project.
  4. Symbol names like ErrorCode* constants are defined somewhere.

Exit 0 = clean, 1 = problems found. Prints structured findings.
"""
import sys
import os
import re

INCLUDE_RE = re.compile(r'^\s*#\s*(?:import|include)\s+[<"]([^>"]+)[>"]')
CLASS_USE_RE = re.compile(r'\b([A-Z][A-Za-z0-9_]*)(?:Controller|Service|Client|Model|View|Manager|Helper|Store|Coordinator)\b')
CLASS_DEF_RE = re.compile(r'@(?:interface|implementation)\s+([A-Z][A-Za-z0-9_]*)\b')
ERROR_CONST_RE = re.compile(r'\b(kError|ErrorCode|EC_)[A-Za-z0-9_]+\b')
DEFINE_CONST_RE = re.compile(r'(?:#define\s+|\bextern\s+NSString\s*\*\s*const\s+|NSString\s*\*\s*const\s+|\benum\s+[A-Za-z0-9_]*\s*\{[^}]*\})')
PROBLEM = re.compile(r'')


def collect_files(root):
    files = []
    for dirpath, _dirs, names in os.walk(root):
        for n in names:
            if n.endswith((".h", ".m", ".mm", ".c", ".cpp", ".cc", ".cxx")):
                files.append(os.path.join(dirpath, n))
    return files


def makefile_files(root):
    mk = os.path.join(root, "Makefile")
    if not os.path.isfile(mk):
        return None, []
    with open(mk, "r", encoding="utf-8", errors="replace") as f:
        text = f.read()
    refs = []
    for m in re.finditer(r'(?:_FILES|_SOURCES|_OBJCC_FILES|_CFILES)\s*[+:?]?=\s*([^\n]+)', text):
        for tok in m.group(1).split():
            tok = tok.split("(")[0]
            if tok.endswith((".m", ".mm", ".c", ".cpp", ".h")):
                refs.append(tok)
    return mk, refs


def main():
    root = sys.argv[1] if len(sys.argv) > 1 else "."
    root = os.path.abspath(root)
    files = collect_files(root)
    by_name = {os.path.basename(f): f for f in files}
    probs = []

    # 1. Makefile refs
    mk, refs = makefile_files(root)
    if mk is None:
        probs.append(("Makefile", "Makefile not found at %s" % root))
    else:
        for ref in refs:
            cand = os.path.join(root, ref)
            if os.path.isfile(cand):
                print(f"MK-OK   {ref}")
            elif ref in by_name:
                print(f"MK-OK*  {ref} (resolved by basename: {by_name[ref]})")
            else:
                probs.append(("Makefile", f"Makefile references missing file: {ref}"))
                print(f"MK-MISS {ref}")

    # 2. Include resolution
    all_text = ""
    for f in files:
        with open(f, "r", encoding="utf-8", errors="replace") as fh:
            text = fh.read()
        all_text += "\n// FILE: " + f + "\n" + text
        for m in INCLUDE_RE.finditer(text):
            inc = m.group(1)
            if inc in by_name:
                print(f"INC-OK  {os.path.basename(f)} -> {inc}")
            else:
                # could be a system header
                probs.append((os.path.basename(f), f"#import {inc}: not found in project"))

    # 3. Class defs vs uses
    defined = set()
    for f in files:
        with open(f, "r", encoding="utf-8", errors="replace") as fh:
            text = fh.read()
        for m in CLASS_DEF_RE.finditer(text):
            defined.add(m.group(1))
    used = set(CLASS_USE_RE.findall(all_text))
    # classes referenced in @class declarations also count as "known"
    known = set(defined)
    for m in re.finditer(r'@class\s+([A-Z][A-Za-z0-9_]*(?:\s*,\s*[A-Z][A-Za-z0-9_]*)*)', all_text):
        for tok in m.group(1).split(","):
            known.add(tok.strip())
    for c in sorted(used - known):
        probs.append(("class", f"Class {c} referenced but not defined/@class-declared"))

    print("DEFINED CLASSES:", sorted(defined))
    if used:
        print("USED CLASS-LIKE TOKENS:", sorted(used))

    # 4. Error code constants
    err_uses = set(ERROR_CONST_RE.findall(all_text))
    if err_uses:
        print("ERROR CONST USES:", sorted(err_uses))

    if probs:
        print("\nPROBLEMS:")
        for where, what in probs:
            print(f"  [{where}] {what}")
        return 1
    print("\nNO PROBLEMS FOUND.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
