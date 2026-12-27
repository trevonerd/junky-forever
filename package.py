"""Reproducible, addon-only archive. Run from the repository root."""
from hashlib import sha256
from pathlib import Path
import re
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

root = Path("ValoreScarti")
files = ["Icon.tga", "Inventory.lua", "Merchant.lua", "ValoreScarti.lua", "ValoreScarti.toc"]
toc = (root / files[-1]).read_text()
assert re.findall(r"^(.+\.lua)$", toc, re.M) == files[1:-1]
version = re.search(r"^## Version: (\d+\.\d+\.\d+(?:-(?:alpha|beta)\.[1-9]\d*)?)$", toc, re.M)[1]
out = Path(f"Junky-Forever-{version}.zip")
with ZipFile(out, "w") as archive:
    for name in files:
        path = root / name
        assert path.is_file() and not path.is_symlink()
        info = ZipInfo(path.as_posix(), (2026, 12, 27, 0, 0, 0))
        info.external_attr = 0o100644 << 16
        archive.writestr(info, path.read_bytes(), compress_type=ZIP_DEFLATED)
print(sha256(out.read_bytes()).hexdigest(), out)
