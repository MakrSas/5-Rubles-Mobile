#!/usr/bin/env python3
"""Package an unsigned device app as an IPA."""
from pathlib import Path
import os
import stat
import sys
import zipfile

app, output = map(Path, sys.argv[1:])
if not (app / "5Rubles").is_file():
    raise SystemExit(f"Missing iOS executable in {app}")
output.parent.mkdir(parents=True, exist_ok=True)
temporary = output.with_suffix(output.suffix + ".tmp")
with zipfile.ZipFile(temporary, "w", zipfile.ZIP_DEFLATED, compresslevel=1) as archive:
    for path in sorted(app.rglob("*")):
        name = "Payload/" + app.name + "/" + path.relative_to(app).as_posix()
        if path.is_symlink():
            entry = zipfile.ZipInfo(name)
            entry.create_system = 3
            entry.external_attr = (stat.S_IFLNK | 0o777) << 16
            archive.writestr(entry, os.readlink(path))
        elif path.is_file():
            archive.write(path, name)
os.replace(temporary, output)
print(output)
