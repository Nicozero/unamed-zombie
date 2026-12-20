import importlib.util
import json
import tempfile
import unittest
from pathlib import Path

MODULE_PATH = Path(__file__).resolve().parents[1] / "tools" / "unity_animation_inventory.py"
SPEC = importlib.util.spec_from_file_location("unity_animation_inventory", MODULE_PATH)
INVENTORY = importlib.util.module_from_spec(SPEC)
assert SPEC.loader is not None
SPEC.loader.exec_module(INVENTORY)


class UnityAnimationInventoryTests(unittest.TestCase):
    def test_parses_transform_curves_timing_loop_and_events(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            clip = root / "Assets" / "AnimationClip" / "Zombie" / "Attack.anim"
            clip.parent.mkdir(parents=True)
            clip.write_text("""%YAML 1.1
--- !u!74 &7400000
AnimationClip:
  m_Name: Attack
  serializedVersion: 6
  m_Legacy: 1
  m_RotationCurves:
  - curve:
      m_Curve:
      - time: 0
        value: {x: 0, y: 0, z: 0, w: 1}
      - time: 0.5
        value: {x: 0, y: 0.2, z: 0, w: 0.98}
    path: Bip01/Bip01 Spine
  m_PositionCurves: []
  m_ScaleCurves: []
  m_FloatCurves:
  - curve:
      m_Curve:
      - time: 0
        value: 0
      - time: 1.2
        value: 1
    attribute: m_Enabled
    path: Effects/Hitbox
    classID: 1
  m_PPtrCurves: []
  m_SampleRate: 30
  m_WrapMode: 2
  m_AnimationClipSettings:
    m_StartTime: 0
    m_StopTime: 1
    m_LoopTime: 0
    m_LoopBlend: 0
    m_CycleOffset: 0
    m_Mirror: 0
  m_Events:
  - time: 0.4
    functionName: ApplyHit
  - time: 1.5
    functionName: EndAttack
    data: SFX_Attack
    objectReferenceParameter: {fileID: 0}
    floatParameter: 0
    intParameter: 0
    messageOptions: 0
""", encoding="utf-8")
            Path(str(clip) + ".meta").write_text(
                "fileFormatVersion: 2\nguid: 0123456789abcdef0123456789abcdef\n",
                encoding="utf-8",
            )
            result = INVENTORY.parse_animation_clip(clip, root)
            self.assertEqual(result["name"], "Attack")
            self.assertEqual(result["guid"], "0123456789abcdef0123456789abcdef")
            self.assertEqual(result["sample_rate"], 30.0)
            self.assertEqual(result["clip_wrap_mode"], 2)
            self.assertEqual(result["duration"], 1.5)
            self.assertEqual(result["settings_duration"], 1.0)
            self.assertEqual(result["last_event_time"], 1.5)
            self.assertTrue(result["settings_duration_exceeded_by_data"])
            self.assertFalse(result["loop_time"])
            self.assertEqual(result["curve_counts"]["m_RotationCurves"], 1)
            self.assertEqual(result["key_counts"]["m_RotationCurves"], 2)
            self.assertEqual(result["curves"]["m_RotationCurves"][0]["path"], "Bip01/Bip01 Spine")
            self.assertEqual(result["curves"]["m_FloatCurves"][0]["attribute"], "m_Enabled")
            self.assertEqual(result["event_count"], 2)
            self.assertEqual(result["events"][0]["function_name"], "ApplyHit")
            self.assertEqual(result["events"][0]["data"], "")
            self.assertEqual(result["events"][1]["data"], "SFX_Attack")
            self.assertEqual(result["events"][1]["int_parameter"], 0)

    def test_build_inventory_recurses_and_reports_duplicate_names(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            directory = root / "Assets" / "AnimationClip"
            for sub in ("0", "1"):
                folder = directory / sub
                folder.mkdir(parents=True)
                (folder / "Idle.anim").write_text("""--- !u!74 &7400000
AnimationClip:
  m_Name: Idle
  m_PositionCurves: []
  m_RotationCurves: []
  m_CompressedRotationCurves: []
  m_EulerCurves: []
  m_ScaleCurves: []
  m_FloatCurves: []
  m_PPtrCurves: []
  m_SampleRate: 30
  m_AnimationClipSettings:
    m_StartTime: 0
    m_StopTime: 0.5
    m_LoopTime: 1
  m_Events: []
""", encoding="utf-8")
            result = INVENTORY.build_inventory(root)
            self.assertEqual(result["clip_count"], 2)
            self.assertEqual(result["total_curve_count"], 0)
            self.assertEqual(result["duplicate_clip_names"], {"Idle": 2})
            self.assertTrue(all(clip["loop_time"] for clip in result["clips"]))


if __name__ == "__main__":
    unittest.main()
