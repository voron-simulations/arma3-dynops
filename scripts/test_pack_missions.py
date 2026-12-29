import hashlib
import pathlib
import struct
import tempfile
import unittest

from pack_missions import mission_files, pbo


def unpack(data: bytes) -> dict[str, bytes]:
    """Reads a PBO back without sharing any code with the packer."""
    entries, at = [], 0
    while True:
        end = data.index(b"\0", at)
        name = data[at:end].decode()
        *_, size = struct.unpack_from("<5I", data, end + 1)
        at = end + 21
        if not name:
            break
        entries.append((name, size))
    files = {}
    for name, size in entries:
        files[name] = data[at : at + size]
        at += size
    assert data[at:] == b"\0" + hashlib.sha1(data[:at]).digest()
    return files


class PackMissions(unittest.TestCase):
    def test_round_trip(self):
        files = {"mission.sqm": b"version=54;", "scripts\\a.sqf": b"", "b.bin": bytes(range(256))}
        self.assertEqual(unpack(pbo(files)), files)

    def test_output_does_not_depend_on_file_order(self):
        self.assertEqual(pbo({"a": b"1", "b": b"2"}), pbo({"b": b"2", "a": b"1"}))

    def test_nested_files_use_backslashes(self):
        with tempfile.TemporaryDirectory(dir=pathlib.Path(__file__).parent) as name:
            folder = pathlib.Path(name)
            (folder / "sub").mkdir()
            (folder / "sub" / "x.sqf").write_bytes(b"x")
            self.assertEqual(mission_files(folder), {"sub\\x.sqf": b"x"})


if __name__ == "__main__":
    unittest.main()
