"""build-debs.py OUT [VERSION]: a .deb for each architecture, of the wheels on PyPI. Without OUT: the newest package version."""
import hashlib
import json
import re
import shutil
import subprocess
import sys
import urllib.request
import zipfile
from pathlib import Path

REVISION = 1        # up by one when only the packaging changes
# Debian's name -> the wheel, and the oldest glibc it runs on
ARCHITECTURES = {"amd64": (r"manylinux.*_x86_64", "2.17"), "arm64": (r"manylinux.*_aarch64", "2.28")}

out = Path(sys.argv[1]) if len(sys.argv) > 1 else None
release = f"/{sys.argv[2]}" if len(sys.argv) > 2 else ""
with urllib.request.urlopen(f"https://pypi.org/pypi/mpee{release}/json", timeout=60) as answer:
    found = json.load(answer)
version = f"{found['info']['version']}-{REVISION}"
print(version)
if not out:
    sys.exit()

for architecture, (wheel, glibc) in ARCHITECTURES.items():
    match = [f for f in found["urls"] if re.search(wheel + r"\.whl$", f["filename"])]
    if len(match) != 1:
        sys.exit(f"{version}: {len(match)} files for {wheel}, expected 1")
    root = out / architecture
    shutil.rmtree(root, ignore_errors=True)
    library = root / "usr/lib/mpee"
    library.mkdir(parents=True)
    file = out / f"{architecture}.whl"
    with urllib.request.urlopen(match[0]["url"], timeout=300) as answer:
        file.write_bytes(answer.read())
    if hashlib.sha256(file.read_bytes()).hexdigest() != match[0]["digests"]["sha256"]:
        sys.exit(f"{file}: not the file that PyPI describes")
    zipfile.ZipFile(file).extractall(library)
    file.unlink()

    # Debian's Python alone, without what else is installed for it: mpee needs nothing more.
    program = root / "usr/bin/mpee"
    program.parent.mkdir()
    program.write_text('#!/usr/bin/python3 -IS\nimport sys\nsys.path.insert(0, "/usr/lib/mpee")\n'
                       "from mpee.cli import main\nsys.exit(main())\n")
    copyright = root / "usr/share/doc/mpee/copyright"
    copyright.parent.mkdir(parents=True)
    shutil.copy(Path(__file__).parent / "LICENSE", copyright)
    for path in [root, *root.rglob("*")]:
        path.chmod(0o755 if path.is_dir() or path == program else 0o644)
    size = sum(p.stat().st_size for p in root.rglob("*") if p.is_file()) // 1024
    control = root / "DEBIAN/control"
    control.parent.mkdir(mode=0o755)
    control.write_text(f"""Package: mpee
Version: {version}
Architecture: {architecture}
Maintainer: MPEE <punnerud@users.noreply.github.com>
Bugs: https://github.com/punnerud/mpee/issues
Installed-Size: {size}
Depends: python3 (>= 3.8), libc6 (>= {glibc}), libgcc-s1
Section: science
Priority: optional
Homepage: https://punnerud.github.io/mpee/
Description: offline routes, distance matrices and route planning for vehicles
 Reads a map from OpenStreetMap once. After that it finds routes, addresses and
 plans for many vehicles without a network. It also has OSRM's tools and HTTP API.
""")
    # Python's compiled files: made now, and gone with the package.
    for name, does in (("postinst", '[ "$1" != configure ] || py3compile -p mpee /usr/lib/mpee'), ("prerm", "py3clean -p mpee")):
        script = control.parent / name
        script.write_text(f"#!/bin/sh\nset -e\n{does}\n")
        script.chmod(0o755)
    # xz: Debian's older dpkg can't read zstd, which Ubuntu chooses.
    subprocess.run(["dpkg-deb", "-Zxz", "--build", "--root-owner-group", root, out / f"mpee_{version}_{architecture}.deb"],
                   check=True, stdout=subprocess.DEVNULL)
    shutil.rmtree(root)
