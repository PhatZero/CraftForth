from pathlib import Path
import re
import subprocess
import shutil

ROOT = Path(__file__).resolve().parents[1]
ADDON = ROOT / "CraftForth"
TOC = ADDON / "CraftForth.toc"
def manifest_files():
    files = []
    seen = set()
    for line in TOC.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        path = (ADDON / line.replace("\\", "/")).resolve()
        if not path.is_relative_to(ADDON.resolve()) or not path.is_file():
            raise ValueError(f"Invalid TOC entry: {line}")
        if path in seen or path.suffix.lower() not in {".lua", ".xml"}:
            raise ValueError(f"Duplicate or unsupported TOC entry: {line}")
        seen.add(path)
        files.append(path)
    return files

def validate():
    text = TOC.read_text(encoding="utf-8")
    if not re.search(r"^## Interface: 16001$", text, re.M):
        raise ValueError("Unexpected target interface")
    version = re.search(r"^## Version: ([\w.\-]+)$", text, re.M)
    if not version:
        raise ValueError("Missing version")
    bootstrap = (ADDON / "Core/Bootstrap.lua").read_text(encoding="utf-8")
    if f'ns.version = "{version[1]}"' not in bootstrap:
        raise ValueError("Version mismatch")
    files = manifest_files()
    if not files:
        raise ValueError("Empty runtime")
    if set(ADDON.rglob("*.lua")) != {p for p in files if p.suffix == ".lua"}:
        raise ValueError("Unlisted runtime Lua files")
    compiler = shutil.which("luac5.1")
    if not compiler:
        raise RuntimeError("Lua 5.1 compiler required")
    for p in files:
        if p.suffix == ".lua":
            subprocess.run([compiler, "-p", str(p)], check=True)
    print(f"Validated {len(files)} runtime files; version {version[1]}")
    return version[1]

if __name__ == "__main__":
    validate()
