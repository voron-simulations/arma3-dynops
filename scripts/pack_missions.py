"""Packs every folder under missions/ into mpmissions/<folder>.pbo.

HEMTT only builds PBOs from addons/, so missions are packed here and picked up
by the `include` list in .hemtt/project.toml. The output depends on nothing but
the mission files, so an unchanged mission keeps its checksum and players do not
download it again after every nightly.
"""

import hashlib
import pathlib
import struct


def entry(name: str, size: int) -> bytes:
    # Name, then packing method (0: uncompressed), original size, reserved,
    # timestamp and stored size.
    return name.encode() + b"\0" + struct.pack("<5I", 0, 0, 0, 0, size)


def pbo(files: dict[str, bytes]) -> bytes:
    ordered = sorted(files.items())
    header = b"".join(entry(name, len(data)) for name, data in ordered)
    body = header + entry("", 0) + b"".join(data for _, data in ordered)
    return body + b"\0" + hashlib.sha1(body).digest()


def mission_files(folder: pathlib.Path) -> dict[str, bytes]:
    return {
        "\\".join(path.relative_to(folder).parts): path.read_bytes()
        for path in folder.rglob("*")
        if path.is_file()
    }


def main() -> None:
    root = pathlib.Path(__file__).parent.parent
    output = root / "mpmissions"
    output.mkdir(exist_ok=True)
    for folder in sorted(path for path in (root / "missions").iterdir() if path.is_dir()):
        target = output / f"{folder.name}.pbo"
        target.write_bytes(pbo(mission_files(folder)))
        print(target.relative_to(root))


if __name__ == "__main__":
    main()
