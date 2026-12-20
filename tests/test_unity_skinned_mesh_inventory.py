import tempfile
import unittest
from pathlib import Path

from tools.unity_skinned_mesh_inventory import build_inventory, inspect_mesh


class UnitySkinnedMeshInventoryTests(unittest.TestCase):
    def test_inspects_skin_weights_bind_poses_and_vertex_streams(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            mesh = root / "Assets" / "Mesh" / "Avatar.asset"
            mesh.parent.mkdir(parents=True)
            mesh.write_text(
                """Mesh:
  m_Skin:
  - weight[0]: 1
    weight[1]: 0
    weight[2]: 0
    weight[3]: 0
    boneIndex[0]: 2
    boneIndex[1]: 0
    boneIndex[2]: 0
    boneIndex[3]: 0
  m_BindPose:
  - e00: 1
    e01: 0
    e02: 0
    e03: 0
  m_VertexData:
    m_VertexCount: 1
    m_Channels:
    - stream: 0
      offset: 0
      format: 0
      dimension: 3
    - stream: 1
      offset: 0
      format: 0
      dimension: 2
""",
                encoding="utf-8",
            )
            (mesh.parent / "Avatar.asset.meta").write_text(
                "fileFormatVersion: 2\nguid: 0123456789abcdef0123456789abcdef\n",
                encoding="utf-8",
            )
            item = inspect_mesh(mesh, root)
            self.assertEqual(item["vertex_count"], 1)
            self.assertEqual(item["skin_record_count"], 1)
            self.assertEqual(item["bind_pose_count"], 1)
            self.assertEqual(item["max_bone_index"], 2)
            self.assertEqual(item["vertex_streams"], [0, 1])
            self.assertTrue(item["skin_record_count_matches_vertices"])
            self.assertEqual(item["guid"], "0123456789abcdef0123456789abcdef")

    def test_links_skinned_mesh_to_renderer_by_meta_guid(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            mesh_dir = root / "Assets" / "Mesh"
            mesh_dir.mkdir(parents=True)
            mesh = mesh_dir / "Avatar.asset"
            mesh.write_text(
                """Mesh:
  m_Skin:
  - weight[0]: 1
    weight[1]: 0
    weight[2]: 0
    weight[3]: 0
    boneIndex[0]: 0
    boneIndex[1]: 0
    boneIndex[2]: 0
    boneIndex[3]: 0
  m_BindPose:
  - e00: 1
  m_VertexData:
    m_VertexCount: 1
""",
                encoding="utf-8",
            )
            (mesh_dir / "Avatar.asset.meta").write_text(
                "guid: aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\n", encoding="utf-8"
            )
            prefab_dir = root / "Assets" / "PrefabInstance"
            prefab_dir.mkdir(parents=True)
            (prefab_dir / "Avatar.prefab").write_text(
                """--- !u!1 &1
GameObject:
  m_Name: RootBone
--- !u!1 &2
GameObject:
  m_Name: ChildBone
--- !u!4 &10
Transform:
  m_GameObject: {fileID: 1}
  m_Father: {fileID: 0}
--- !u!4 &11
Transform:
  m_GameObject: {fileID: 2}
  m_Father: {fileID: 10}
--- !u!137 &123
SkinnedMeshRenderer:
  m_Mesh: {fileID: 4300000, guid: aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa, type: 2}
  m_Bones:
  - {fileID: 10}
  - {fileID: 11}
  m_RootBone: {fileID: 10}
""",
                encoding="utf-8",
            )
            report = build_inventory(root)
            self.assertEqual(report["mesh_count_with_skin_or_bind_pose_data"], 1)
            self.assertEqual(report["meshes_with_renderer_reference"], 1)
            link = report["meshes"][0]["renderer_references"][0]
            self.assertEqual(link["bone_reference_count"], 2)
            self.assertEqual(link["root_bone_file_id"], "10")
            self.assertEqual(link["root_bone_name"], "RootBone")
            self.assertEqual(link["bone_names"], ["RootBone", "ChildBone"])
            self.assertEqual(link["bone_hierarchy"][1]["parent_name"], "RootBone")


if __name__ == "__main__":
    unittest.main()
