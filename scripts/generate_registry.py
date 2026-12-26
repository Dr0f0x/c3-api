#!/usr/bin/env python3
"""Generate C3 registry metadata for the c3api source library.

The script reads ``manifest.json`` from the built ``c3api.c3l`` archive and
writes the registry files expected by ``c3c fetch``:

- ``<registry-dir>/index.json``
- ``<registry-dir>/info/<namespace>/<library>``

Existing version entries are preserved so the metadata can accumulate
releases across workflow runs.
"""

import argparse
import datetime
import hashlib
import json
import sys
import zipfile
from pathlib import Path

NAMESPACE = "Dr0f0x"
REPO = "Dr0f0x/c3-api"
EXPECTED_LIBRARY = "c3api"
BASE_DIR = Path(__file__).resolve().parent.parent
DEFAULT_C3L = BASE_DIR / "build" / "c3api.c3l"
DEFAULT_REGISTRY_DIR = BASE_DIR / "registry"


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with open(path, "rb") as file:
        while chunk := file.read(65536):
            digest.update(chunk)
    return digest.hexdigest()


def read_manifest(c3l_path: Path) -> dict:
    if not c3l_path.is_file():
        sys.exit(f"Error: archive {c3l_path} does not exist")

    try:
        with zipfile.ZipFile(c3l_path) as archive:
            manifest_bytes = archive.read("manifest.json")
    except KeyError:
        sys.exit(f"Error: archive {c3l_path} is missing manifest.json")
    except (OSError, zipfile.BadZipFile) as error:
        sys.exit(f"Error: could not read archive {c3l_path}: {error}")

    try:
        manifest = json.loads(manifest_bytes)
    except json.JSONDecodeError as error:
        sys.exit(f"Error: invalid manifest.json in {c3l_path}: {error}")

    if not isinstance(manifest, dict):
        sys.exit(f"Error: manifest.json in {c3l_path} must be a JSON object")

    return manifest


def load_existing_json(path: Path, description: str) -> dict:
    if not path.exists():
        return {}

    try:
        with open(path, "r", encoding="utf-8") as file:
            data = json.load(file)
    except (OSError, json.JSONDecodeError) as error:
        sys.exit(f"Error: could not parse existing {description} {path}: {error}")

    if not isinstance(data, dict):
        sys.exit(f"Error: existing {description} {path} must be a JSON object")

    return data


def write_json(path: Path, data: dict) -> None:
    with open(path, "w", encoding="utf-8") as file:
        json.dump(data, file, indent=2)
        file.write("\n")


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Generate C3 registry metadata for the c3api library."
    )
    parser.add_argument(
        "--c3l",
        type=Path,
        default=DEFAULT_C3L,
        help="Path to the built c3api.c3l archive",
    )
    parser.add_argument(
        "--registry-dir",
        type=Path,
        default=DEFAULT_REGISTRY_DIR,
        help="Target directory for registry files",
    )
    args = parser.parse_args()

    c3l_path = args.c3l
    registry_dir = args.registry_dir
    info_dir = registry_dir / "info" / NAMESPACE
    index_file = registry_dir / "index.json"

    manifest = read_manifest(c3l_path)
    name = manifest.get("provides")
    version = manifest.get("version")

    if not isinstance(name, str) or not name:
        sys.exit(f"Error: {c3l_path} manifest must define 'provides'")
    if name != EXPECTED_LIBRARY:
        sys.exit(
            f"Error: {c3l_path} provides '{name}', expected '{EXPECTED_LIBRARY}'"
        )
    if not isinstance(version, str) or not version:
        sys.exit(f"Error: {c3l_path} manifest must define 'version'")

    description = manifest.get("description", "")
    if not isinstance(description, str):
        sys.exit(f"Error: {c3l_path} manifest 'description' must be a string")

    tags = manifest.get("tags", [])
    if not isinstance(tags, list):
        sys.exit(f"Error: {c3l_path} manifest 'tags' must be a list")

    now = datetime.datetime.now(datetime.timezone.utc).isoformat()
    checksum = f"sha256:{sha256_file(c3l_path)}"
    size = c3l_path.stat().st_size
    download_url = (
        f"https://github.com/{REPO}/releases/download/{name}-v{version}/{name}.c3l"
    )

    index_data = load_existing_json(index_file, "index.json")
    existing_libraries = index_data.get("libraries", [])
    if not isinstance(existing_libraries, list):
        sys.exit(f"Error: existing index.json {index_file} has invalid 'libraries'")
    index_map = {
        entry.get("library") or entry.get("name"): entry
        for entry in existing_libraries
        if isinstance(entry, dict)
    }

    info_file = info_dir / name
    existing_info = load_existing_json(info_file, "library info")
    existing_versions = existing_info.get("versions", {})
    if not isinstance(existing_versions, dict):
        sys.exit(f"Error: existing library info {info_file} has invalid 'versions'")

    lib_id = f"{NAMESPACE}/{name}"
    info_data = {
        "library": lib_id,
        "description": description,
        "latest": existing_info.get("latest", version),
        "updated": existing_info.get("updated", now),
        "tags": tags,
        "versions": dict(existing_versions),
    }

    if version not in info_data["versions"]:
        info_data["versions"][version] = {
            "url": download_url,
            "checksum": checksum,
            "size": size,
            "published": now,
        }
        info_data["latest"] = version
        info_data["updated"] = now

    info_dir.mkdir(parents=True, exist_ok=True)
    write_json(info_file, info_data)

    index_map[lib_id] = {
        "library": lib_id,
        "description": description,
        "latest": info_data["latest"],
        "updated": info_data["updated"],
        "tags": tags,
        "versions": sorted(info_data["versions"].keys()),
    }
    index_data["libraries"] = sorted(
        index_map.values(), key=lambda entry: entry["library"]
    )
    write_json(index_file, index_data)


if __name__ == "__main__":
    main()
