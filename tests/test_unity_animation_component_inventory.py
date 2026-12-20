import importlib.util
import json
import tempfile
import unittest
from pathlib import Path

MODULE_PATH = Path(__file__).resolve().parents[1] / "tools" / "unity_animation_component_inventory.py"
SPEC = importlib.util.spec_from_file_location("unity_animation_component_inventory", MODULE_PATH)
INVENTORY = importlib.util.module_from_spec(SPEC)
assert SPEC.loader is not None
SPEC.loader.exec_module(INVENTORY)


class UnityAnimationComponentInventoryTests(unittest.TestCase):
    def test_maps_legacy_animation_component_to_default_and_available_clips(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            assets = root / "Assets"
            clips = assets / "AnimationClip"
            prefabs = assets / "PrefabInstance"
            clips.mkdir(parents=True)
            prefabs.mkdir(parents=True)
            guid_a = "0123456789abcdef0123456789abcdef"
            guid_b = "abcdef0123456789abcdef0123456789"
            clip_a = clips / "Idle.anim"
            clip_b = clips / "Attack.anim"
            clip_a.write_text("--- !u!74 &7400000\nAnimationClip:\n  m_Name: Idle\n", encoding="utf-8")
            clip_b.write_text("--- !u!74 &7400000\nAnimationClip:\n  m_Name: Attack\n", encoding="utf-8")
            Path(str(clip_a) + ".meta").write_text(f"guid: {guid_a}\n", encoding="utf-8")
            Path(str(clip_b) + ".meta").write_text(f"guid: {guid_b}\n", encoding="utf-8")
            prefab = prefabs / "Zombie.prefab"
            prefab.write_text(f"""--- !u!1 &1
GameObject:
  m_Name: ZombieRoot
--- !u!111 &111
Animation:
  m_GameObject: {{fileID: 1}}
  m_Enabled: 1
  m_Animation: {{fileID: 7400000, guid: {guid_a}, type: 2}}
  m_Animations:
  - {{fileID: 7400000, guid: {guid_a}, type: 2}}
  - {{fileID: 7400000, guid: {guid_b}, type: 2}}
  m_WrapMode: 0
  m_PlayAutomatically: 1
  m_AnimatePhysics: 0
  m_CullingType: 1
""", encoding="utf-8")
            clip_inventory = root / "clip_inventory.json"
            clip_inventory.write_text(json.dumps({"clips": [
                {"guid": guid_a, "source": "Assets/AnimationClip/Idle.anim", "name": "Idle"},
                {"guid": guid_b, "source": "Assets/AnimationClip/Attack.anim", "name": "Attack"},
            ]}), encoding="utf-8")
            result = INVENTORY.build_component_inventory(root, clip_inventory)
            self.assertEqual(result["component_count"], 1)
            self.assertEqual(result["source_asset_count"], 1)
            self.assertEqual(result["unique_referenced_clip_count"], 2)
            component = result["components"][0]
            self.assertEqual(component["game_object_name"], "ZombieRoot")
            self.assertTrue(component["play_automatically"])
            self.assertEqual(component["wrap_mode"], 0)
            self.assertEqual(component["default_clip"]["guid"], guid_a)
            self.assertEqual(component["clip_references"][0]["role"], "default_clip")
            self.assertEqual(component["clip_references"][1]["name"], "Idle")
            self.assertEqual(component["clip_references"][2]["name"], "Attack")

    def test_empty_animation_component_is_kept_without_false_clip_binding(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            folder = root / "Assets" / "PrefabInstance"
            folder.mkdir(parents=True)
            prefab = folder / "Empty.prefab"
            prefab.write_text("""--- !u!1 &1
GameObject:
  m_Name: Empty
--- !u!111 &2
Animation:
  m_GameObject: {fileID: 1}
  m_Animation: {fileID: 0}
  m_Animations: []
  m_WrapMode: 0
  m_PlayAutomatically: 1
""", encoding="utf-8")
            clips = root / "clips.json"
            clips.write_text(json.dumps({"clips": []}), encoding="utf-8")
            result = INVENTORY.build_component_inventory(root, clips)
            self.assertEqual(result["component_count"], 1)
            self.assertEqual(result["components_with_clips"], 0)
            self.assertEqual(result["total_clip_reference_count"], 0)


if __name__ == "__main__":
    unittest.main()
