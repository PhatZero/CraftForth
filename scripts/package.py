from zipfile import ZipFile, ZIP_DEFLATED
from validate import ROOT, ADDON, TOC, manifest_files, validate

version = validate()
out = ROOT / "dist"
out.mkdir(exist_ok=True)
target = out / f"CraftForth-{version}.zip"
files = [TOC, *manifest_files(), ADDON / 'THIRD_PARTY_LICENSE.txt']
with ZipFile(target, "w", ZIP_DEFLATED) as archive:
    for p in sorted(files):
        archive.write(p, p.relative_to(ROOT).as_posix())
with ZipFile(target) as archive:
    assert archive.testzip() is None
    assert set(archive.namelist()) == {p.relative_to(ROOT).as_posix() for p in files}
print(target)
