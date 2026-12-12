"""QA External iOS — validação estática do projeto Theos + backend."""
import plistlib
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]  # projeto-external-ios/
APP = ROOT / "app"
BACKEND = ROOT / "backend"
SPEC_CODES = {
    "INVALID_KEY", "KEY_EXPIRED", "DEVICE_LIMIT", "GAME_NOT_FOUND",
    "FUNCTION_NOT_FOUND", "FUNCTION_INACTIVE", "UP_TO_DATE", "NETWORK",
    "CHECKSUM_MISMATCH", "FILE_NOT_FOUND_IN_CONTAINER", "BACKUP_FAILED",
    "REPLACE_FAILED", "RESTORE_FAILED", "INCOMPATIBLE_IOS", "EXPLOIT_FAILED",
    "ACCESS_GRANT_FAILED", "APP_GROUP_MISSING", "PERMISSION_DENIED",
}
results = []


def check(name, ok, detail=""):
    results.append((name, ok, detail))
    print(("PASS " if ok else "FAIL ") + name + (f" — {detail}" if detail and not ok else ""))


# 1) plists XML válidos
for plist_name in ("ExternaliOS-Info.plist", "entitlements.plist"):
    path = APP / plist_name
    try:
        with open(path, "rb") as fh:
            plistlib.load(fh)
        check(f"plist válido: {plist_name}", True)
    except Exception as e:
        check(f"plist válido: {plist_name}", False, str(e))

# 2) Makefile referências existem
makefile = (APP / "Makefile").read_text(encoding="utf-8")
dirs = re.findall(r"Sources/\*\.\w+", makefile)
check("Makefile referencia Sources", bool(dirs), makefile[:80])
for pattern in ("ExternaliOS_FILES", "ExternaliOS_RESOURCE_DIRS", "application.mk"):
    check(f"Makefile contém {pattern}", pattern in makefile)
for lang in ("pt-BR", "en", "es"):
    check(f"Localizable.strings existe ({lang})",
          (APP / "Resources" / f"{lang}.lproj" / "Localizable.strings").is_file())

# 3) strings: parse básico + paridade de chaves entre idiomas
keys_by_lang = {}
for lang in ("pt-BR", "en", "es"):
    text = (APP / "Resources" / f"{lang}.lproj" / "Localizable.strings").read_text(encoding="utf-8")
    entries = re.findall(r'^"([^"]+)"\s*=\s*"((?:[^"\\]|\\.)*)"\s*;', text, re.M)
    keys_by_lang[lang] = {k for k, _ in entries}
    check(f"strings {lang}: {len(entries)} entradas parseadas", len(entries) >= 40)
base = keys_by_lang.get("pt-BR", set())
for lang in ("en", "es"):
    missing = base - keys_by_lang[lang]
    extra = keys_by_lang[lang] - base
    check(f"strings {lang}: paridade de chaves com pt-BR",
          not missing and not extra,
          f"faltam={sorted(missing)[:5]} extras={sorted(extra)[:5]}")

# 4) códigos de erro do app batem com a SPEC
xerror = (APP / "Sources" / "XError.m").read_text(encoding="utf-8")
app_codes = set(re.findall(r'return @"([A-Z_]+)"', xerror)) - {"UNKNOWN"}
check("ErrorCodes do app == SPEC §6", app_codes == SPEC_CODES,
      f"app={sorted(app_codes - SPEC_CODES)} spec={sorted(SPEC_CODES - app_codes)}")
backend_main = (BACKEND / "app" / "main.py").read_text(encoding="utf-8")
backend_codes = {c.strip('"') for c in re.findall(r'"(?:INVALID_KEY|KEY_EXPIRED|DEVICE_LIMIT|GAME_NOT_FOUND|FUNCTION_NOT_FOUND|FUNCTION_INACTIVE|UP_TO_DATE|NETWORK|CHECKSUM_MISMATCH|FILE_NOT_FOUND_IN_CONTAINER|BACKUP_FAILED|REPLACE_FAILED|RESTORE_FAILED|INCOMPATIBLE_IOS|EXPLOIT_FAILED|ACCESS_GRANT_FAILED|APP_GROUP_MISSING|PERMISSION_DENIED)"', backend_main)}
check("Backend usa códigos da SPEC", backend_codes <= SPEC_CODES and len(backend_codes) >= 12,
      f"fora={sorted(backend_codes - SPEC_CODES)} usados={len(backend_codes)}")

# 5) cross-references de #import nos Sources
missing_imports = []
for src in (APP / "Sources").glob("*.mm"):
    for imp in re.findall(r'#import "([^"]+)"', src.read_text(encoding="utf-8")):
        target = (APP / "Sources" / imp) if "/" not in imp else (APP / "Sources" / imp)
        if not target.is_file():
            missing_imports.append(f"{src.name} -> {imp}")
check("imports dos Sources resolvem", not missing_imports, str(missing_imports[:5]))

# 6) camada 3106 vendored
access = APP / "Sources" / "access"
needed = {"bad_query.c", "bad_query.h", "worse_query.m", "worse_query.h",
          "kexploit_opa334.m", "offsets.m", "sandbox_escape.m", "mcm_bridge.m", "mcm_bridge.h"}
present = {p.name for p in access.iterdir() if p.is_file()}
check("camada 3106 vendored completa", needed <= present,
      f"faltando={sorted(needed - present)}")

# 6b) cadeia kernel conectada de verdade
xaccess = (APP / "Sources" / "XAccess.mm").read_text(encoding="utf-8")
chain_ok = all(sym in xaccess for sym in
               ("kexploit_opa334()", "proc_self()", "sandbox_escape(",
                "sandbox_access_is_active()"))
check("cadeia kernel real no XAccess (opa334, proc_self, sandbox_escape, probe)",
      chain_ok)
weak_shim = "__attribute__((weak))" in xaccess
check("shim weak removido", not weak_shim)

# 6c) frameworks/link corretos no Makefile
for needed_flag in ("IOSurface", "LIBRARIES = z", "MobileContainerManager"):
    check(f"Makefile tem {needed_flag}", needed_flag in makefile)

# 6d) matriz de suporte espelha o 3106 (patch-level)
matrix_ok = all(s in xaccess for s in
                ("min < 7 || (min == 7 && pat <= 1)",   # kernel 18.7.1
                 "min < 6 || (min == 6 && pat <= 1)",   # bad_query 26.6.1
                 "min == 7 && pat <= 2",                # worse_query 26.7.2
                 "maj == 27 && min <= 3"))              # 27.x (27.3 experimental)
check("matriz de suporte patch-level == 3106", matrix_ok)

# 7) IDs das funções presentes no app e no backend
for fid in ("ff:hs_alto", "ff:hs_pescoco", "ff:hs_peito",
            "max:hs_alto", "max:hs_pescoco", "max:hs_peito"):
    in_app = fid in (APP / "Sources" / "XModels.mm").read_text(encoding="utf-8")
    in_backend = fid in backend_main
    check(f"ID {fid} no app+backend", in_app and in_backend)

# 8) backend tests
print("\n=== rodando testes do backend ===")
proc = subprocess.run([sys.executable, str(BACKEND / "tests" / "test_api.py")],
                      capture_output=True, text=True, cwd=str(BACKEND))
out = proc.stdout + proc.stderr
ok = ("Ran 35 tests" in out and "\nOK" in out and "FAILED" not in out)
check("backend 35 testes OK", ok, out[-300:])

print("\n=== RESUMO ===")
fails = [r for r in results if not r[1]]
print(f"{len(results) - len(fails)}/{len(results)} checagens passaram")
sys.exit(1 if fails else 0)
