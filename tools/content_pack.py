"""Build and install local Air Force Commander content bundles (Python 3.10+)."""
import argparse
import hashlib
import json
import re
import tempfile
from contextlib import contextmanager
from pathlib import Path
from zipfile import ZIP_STORED, ZipFile

COMMON = {"locales/tr.json", "locales/en.json"}
FILES = {
    "map": COMMON | {"map.json", "vegetation.json", "preview.png", "terrain.bin", "credits.txt"},
    "mission": COMMON | {"mission.json"},
}


def limit(name):
    return {"terrain.bin": 128 << 20, "preview.png": 8 << 20}.get(name, 256 << 10)


def identity(meta):
    kind, key, version = meta["kind"], meta["id"], meta["version"]
    if meta["schema"] != 1 or kind not in FILES or not re.fullmatch(r"[a-z][a-z0-9_]{0,55}", key):
        raise ValueError("Unsupported package type, schema or ID")
    if type(version) is not int or not 1 <= version <= 2147483647:
        raise ValueError("Expected a positive integer version")
    return f"{key}_v{version}"


def inspect(folder, seal=False):
    manifest = folder / "manifest.json"
    if manifest.is_symlink() or manifest.stat().st_size > limit(manifest.name):
        raise ValueError("Invalid manifest")
    meta = json.loads(manifest.read_bytes())
    name = identity(meta)
    files = FILES[meta["kind"]]
    for item in folder.rglob("*"):
        if item.is_symlink() or item.relative_to(folder).as_posix() not in files | {"manifest.json", "locales"}:
            raise ValueError(f"Unexpected file: {item}")
    hashes = {}
    for rel in sorted(files):
        path = folder / rel
        if not path.is_file() or not 0 < path.stat().st_size <= limit(rel):
            raise ValueError(f"Missing or oversized file: {rel}")
        data = path.read_bytes()
        if rel.endswith(".json") and not isinstance(json.loads(data), dict):
            raise ValueError(f"Expected object in {rel}")
        hashes[rel] = hashlib.sha256(data).hexdigest()
    if seal:
        meta["files"] = hashes
        manifest.write_bytes((json.dumps(meta, indent=2) + "\n").encode())
    elif meta.get("files") != hashes:
        raise ValueError("Package checksum mismatch")
    return name, files


def build(folder, destination):
    name, files = inspect(folder)
    destination.mkdir(parents=True, exist_ok=True)
    archive = destination / (name + ".zip")
    with ZipFile(archive, "w", compression=ZIP_STORED) as z:
        for rel in sorted(files | {"manifest.json"}):
            z.write(folder / rel, rel)
    return archive


@contextmanager
def staging(target):
    # On Windows TemporaryDirectory is private to the installer account.
    # Create its sibling with the destination ACL and keep cleanup private.
    with tempfile.TemporaryDirectory(prefix=".work-", dir=target) as tmp:
        folder = target / (".incoming-" + Path(tmp).name)
        folder.mkdir()
        try:
            yield folder
        finally:
            if folder.exists():
                folder.rename(Path(tmp) / "discard")


def install(archive, target):
    target.mkdir(parents=True, exist_ok=True)
    with ZipFile(archive) as z, staging(target) as folder:
        names = z.namelist()
        if len(names) != len(set(names)) or not any(set(names) == f | {"manifest.json"} for f in FILES.values()):
            raise ValueError("Invalid file list")
        (folder / "locales").mkdir(parents=True)
        for rel in names:
            if z.getinfo(rel).file_size > limit(rel):
                raise ValueError(f"Oversized file: {rel}")
            (folder / rel).write_bytes(z.read(rel))
        name, _ = inspect(folder)
        dest = target / name
        if dest.exists():
            if (dest / "manifest.json").read_bytes() != (folder / "manifest.json").read_bytes():
                raise ValueError(f"Version conflict: {name}")
            inspect(dest)
        else:
            folder.rename(dest)
        return dest


def bundle(source_root, target):
    """Seal-checked build + install of every package under source_root (default game content)."""
    installed = []
    for folder in sorted(p for p in source_root.iterdir() if (p / "manifest.json").is_file()):
        with tempfile.TemporaryDirectory() as tmp:
            installed.append(install(build(folder, Path(tmp)), target))
    if not installed:
        raise ValueError(f"No packages in {source_root}")
    return installed


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    for op in ["seal", "check", "build", "install", "bundle"]:
        command = commands.add_parser(op)
        command.add_argument("source", type=Path)
        if op in ["build", "install", "bundle"]:
            command.add_argument("destination", type=Path)
    args = parser.parse_args()
    if args.command == "build":
        print(build(args.source, args.destination))
    elif args.command == "install":
        print(install(args.source, args.destination))
    elif args.command == "bundle":
        for path in bundle(args.source, args.destination):
            print(path)
    else:
        print(inspect(args.source, args.command == "seal")[0])
