import contextlib
import importlib.util
import io
import json
import sys
import tempfile
import unittest
from pathlib import Path

MODULE_PATH = Path(__file__).resolve().parents[1] / "tools" / "import_unity_assets.py"
SPEC = importlib.util.spec_from_file_location("import_unity_assets", MODULE_PATH)
IMPORTER = importlib.util.module_from_spec(SPEC)
assert SPEC.loader is not None
SPEC.loader.exec_module(IMPORTER)


class UnityAssetImporterTests(unittest.TestCase):
    def test_guid_audit_and_supported_asset_copy(self):
        with tempfile.TemporaryDirectory() as temp_dir:
            root = Path(temp_dir)
            source = root / "unity-project"
            assets = source / "Assets"
            texture = assets / "Textures" / "zombie.png"
            texture.parent.mkdir(parents=True)
            texture.write_bytes(b"fake-png-bytes")
            guid = "0123456789abcdef0123456789abcdef"
            Path(str(texture) + ".meta").write_text(f"fileFormatVersion: 2\nguid: {guid}\n", encoding="utf-8")
            mislabeled = assets / "Textures" / "box.png"
            mislabeled.write_bytes(b"\xff\xd8\xfffake-jpeg")

            material = assets / "Materials" / "zombie.mat"
            material.parent.mkdir(parents=True)
            missing_guid = "abcdef0123456789abcdef0123456789"
            material.write_text(
                f"m_Texture: {{fileID: 2800000, guid: {guid}, type: 3}}\n"
                f"m_Missing: {{fileID: 2800000, guid: {missing_guid}, type: 3}}\n",
                encoding="utf-8",
            )

            _all_files, guid_map, counts, unresolved, references = IMPORTER.audit(assets)
            self.assertEqual(guid_map[guid], "Assets/Textures/zombie.png")
            self.assertEqual(counts["textures"], 2)
            self.assertIn(missing_guid, unresolved)
            self.assertEqual(references[".mat"], 1)

            destination = root / "godot" / "assets" / "unity_import"
            stdout = io.StringIO()
            original_argv = sys.argv
            try:
                sys.argv = ["import_unity_assets.py", "--source", str(source), "--destination", str(destination)]
                with contextlib.redirect_stdout(stdout):
                    self.assertEqual(IMPORTER.main(), 0)
            finally:
                sys.argv = original_argv

            copied = destination / "Assets" / "Textures" / "zombie.png"
            self.assertEqual(copied.read_bytes(), b"fake-png-bytes")
            self.assertFalse(Path(str(copied) + ".meta").exists())
            self.assertTrue((destination / "Assets" / "Textures" / "box.jpg").exists())
            self.assertFalse((destination / "Assets" / "Textures" / "box.png").exists())
            copied_material = destination / "_unity_reference" / "Assets" / "Materials" / "zombie.mat"
            self.assertTrue(copied_material.exists())
            manifest = json.loads((destination / "unity_asset_manifest.json").read_text(encoding="utf-8"))
            self.assertEqual(manifest["guid_to_source"][guid], "Assets/Textures/zombie.png")
            self.assertIn(missing_guid, manifest["unresolved_guids"])
            self.assertEqual(manifest["renamed_asset_count"], 1)
            self.assertEqual(manifest["material_reference_file_count"], 1)


if __name__ == "__main__":
    unittest.main()
