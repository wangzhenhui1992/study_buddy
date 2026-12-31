#!/usr/bin/env python3
"""Build the offline animated example from authored sources and a local stem."""

import argparse
from datetime import date
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "content/extensions/cinema"
KIT = ROOT / "tools/content-kit/bin/content-kit.mjs"
sys.dont_write_bytecode = True
sys.path.insert(0, str(SOURCE))
os.environ["OPENBLAS_NUM_THREADS"] = "1"
os.environ["OMP_NUM_THREADS"] = "1"

from lesson import PACK, documents


def kit(*args):
    subprocess.run(["node", KIT, *args, "--packs-root", ROOT / "content/packs"], check=True)


def write_documents(directory, ready, web=False):
    content = documents(ready, web)
    for name, data in content.items():
        path = directory / name
        path.parent.mkdir(exist_ok=True, parents=True)
        path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    kit("validate", directory)
    return content["pack.manifest.json"]["updated_at"]


def freeze_timestamps(original, archive, updated_at):
    # content-kit supplies the checksums. Its wall clock and fflate ZIP
    # timestamps vary per build, so canonicalize only those before verify-sbp.
    today = date.fromisoformat(updated_at)
    stamp = (today.year, today.month, today.day, 0, 0, 0)
    with ZipFile(original) as source, ZipFile(archive, "w") as output:
        for name in sorted(source.namelist()):
            payload = source.read(name)
            if name == "sbp.checksums.json":
                checks = json.loads(payload)
                checks["generated_at"] = updated_at + "T00:00:00.000Z"
                payload = (json.dumps(checks, indent=2) + "\n").encode()
            info = ZipInfo(name, stamp)
            info.create_system = 3
            info.external_attr = 0o100644 << 16
            output.writestr(info, payload, compress_type=ZIP_DEFLATED, compresslevel=6)


def build(root, web, check_only):
    from film import render
    from quality import verify

    directory = root / "web" if web else root
    archive = directory / f"{PACK}.sbp"
    published = directory / PACK
    if check_only:
        kit("validate", published)
        kit("verify-sbp", archive)
        verify(published, archive, web)
        return

    with tempfile.TemporaryDirectory(dir=root, prefix=".render-") as temporary:
        work = Path(temporary)
        pack = work / PACK
        render(pack, web)
        updated = write_documents(pack, ready=True, web=web)
        kit("package", pack, "--out", work / "original.sbp")
        freeze_timestamps(work / "original.sbp", work / archive.name, updated)
        kit("verify-sbp", work / archive.name)
        verify(pack, work / archive.name, web)
        for file in sorted(pack.rglob("*")):
            if file.is_file():
                target = published / file.relative_to(pack)
                target.parent.mkdir(exist_ok=True, parents=True)
                file.replace(target)
        (work / archive.name).replace(archive)
    print(f"Cinema pack ready at {archive}", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=ROOT / "build/cinema")
    parser.add_argument("--web-only", action="store_true", help="Only the light illustrated edition.")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--storyboard", action="store_true", help="Compile and validate the script only.")
    mode.add_argument("--check", action="store_true", help="Validate a previous build without changing it.")
    args = parser.parse_args()
    root = args.out.resolve()
    if not args.check:
        root.mkdir(exist_ok=True, parents=True)
        # No frames rendered until the script and cross-pack references pass.
        write_documents(root / "storyboard" / PACK, ready=False)
        if args.storyboard:
            return
    build(root, web=True, check_only=args.check)
    if not args.web_only:
        build(root, web=False, check_only=args.check)


if __name__ == "__main__":
    main()
