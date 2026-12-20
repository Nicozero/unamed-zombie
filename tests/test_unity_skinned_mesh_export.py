import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))

from unity_skinned_mesh_export import (
    _basis_convert, _build_animation_transform_nodes, _column_major, _glb_document, _is_ancestor_or_self, _matrix_to_trs, _normalize_color_channel, _transform_parent_map, _validate_export_pose, _validate_glb,
)


class SkinnedMeshExportTests(unittest.TestCase):
    def _pose_report(self):
        return {
            "bind_pose_matrix_audit": {
                "matches_inverse_joint_global_times_mesh_global": False,
                "max_abs_error": 11.4471759,
            },
            "rest_pose_deformation_audit": {"max_displacement_units": 1.795},
            "validation": {},
        }

    def test_full_animation_hierarchy_keeps_intermediate_transform_nodes(self):
        def translated(x, y, z):
            return [
                [1.0, 0.0, 0.0, x],
                [0.0, 1.0, 0.0, y],
                [0.0, 0.0, 1.0, z],
                [0.0, 0.0, 0.0, 1.0],
            ]

        parents = {
            "NPCSwat": None,
            "Bip01": "NPCSwat",
            "Spine_00": "Bip01",
            "Bip01 Spine": "Spine_00",
        }
        globals_by_id = {
            "NPCSwat": translated(0, 0, 0),
            "Bip01": translated(1, 0, 0),
            "Spine_00": translated(3, 0, 0),
            "Bip01 Spine": translated(6, 0, 0),
        }
        names = {
            "Bip01": "Bip01",
            "Spine_00": "Spine_00",
            "Bip01 Spine": "Bip01 Spine",
        }
        nodes, node_by_id, top_level = _build_animation_transform_nodes(
            "NPCSwat", ["Bip01 Spine"], parents, globals_by_id, names
        )
        self.assertEqual(top_level, [2])
        self.assertEqual(node_by_id, {"Bip01": 2, "Spine_00": 3, "Bip01 Spine": 4})
        self.assertEqual(nodes[0]["children"], [3])
        self.assertEqual(nodes[1]["children"], [4])
        self.assertAlmostEqual(nodes[0]["translation"][0], 1.0)
        self.assertAlmostEqual(nodes[1]["translation"][0], 2.0)
        self.assertAlmostEqual(nodes[2]["translation"][0], 3.0)

    def test_full_animation_hierarchy_rejects_joint_outside_selected_root(self):
        with self.assertRaisesRegex(ValueError, "not an ancestor"):
            _build_animation_transform_nodes(
                "NPCSwat",
                ["Bip01 Head"],
                {"NPCSwat": None, "Bip01 Head": "OtherRoot", "OtherRoot": None},
                {"NPCSwat": [[1,0,0,0],[0,1,0,0],[0,0,1,0],[0,0,0,1]],
                 "Bip01 Head": [[1,0,0,0],[0,1,0,0],[0,0,1,0],[0,0,0,1]],
                 "OtherRoot": [[1,0,0,0],[0,1,0,0],[0,0,1,0],[0,0,0,1]]},
                {"Bip01 Head": "Bip01 Head"},
            )

    def test_rejects_prefab_pose_mismatch_by_default(self):
        report = self._pose_report()
        with self.assertRaisesRegex(ValueError, "do not match resolved prefab"):
            _validate_export_pose(report, 1e-4)
        self.assertNotIn("export_pose_policy", report)

    def test_preserves_original_bind_pose_only_with_explicit_opt_in(self):
        report = self._pose_report()
        _validate_export_pose(report, 1e-4, preserve_source_pose=True)
        self.assertEqual(report["export_pose_policy"]["mode"], "preserve_source_pose")
        self.assertTrue(report["export_pose_policy"]["serialized_inverse_bind_matrices_preserved"])
        self.assertFalse(report["validation"]["rest_pose_deformation_within_export_tolerance"])
        self.assertTrue(report["validation"]["source_pose_mismatch_preserved"])

    def test_strict_pose_passes_when_hierarchy_and_rest_pose_match(self):
        report = self._pose_report()
        report["bind_pose_matrix_audit"] = {
            "matches_inverse_joint_global_times_mesh_global": True,
            "max_abs_error": 1e-7,
        }
        report["rest_pose_deformation_audit"]["max_displacement_units"] = 1e-7
        _validate_export_pose(report, 1e-4)
        self.assertEqual(report["export_pose_policy"]["mode"], "strict_rest_pose")
        self.assertTrue(report["validation"]["rest_pose_deformation_within_export_tolerance"])
        self.assertFalse(report["validation"]["source_pose_mismatch_preserved"])

    def test_resolves_skeleton_root_parented_above_renderer(self):
        prefab = """--- !u!4 &10
Transform:
  m_Father: {fileID: 0}
--- !u!4 &11
Transform:
  m_Father: {fileID: 10}
--- !u!4 &12
Transform:
  m_Father: {fileID: 11}
"""
        parents = _transform_parent_map(prefab)
        self.assertTrue(_is_ancestor_or_self("10", "12", parents))
        self.assertTrue(_is_ancestor_or_self("11", "12", parents))
        self.assertFalse(_is_ancestor_or_self("12", "10", parents))

    def test_normalizes_unity_unorm8_vertex_colors_for_gltf(self):
        colors = _normalize_color_channel([[255, 128, 0, 255], [0, 64, 192, 128]], 2)
        self.assertEqual(colors[0], (1.0, 128.0 / 255.0, 0.0, 1.0))
        self.assertEqual(colors[1], (0.0, 64.0 / 255.0, 192.0 / 255.0, 128.0 / 255.0))

    def test_normalizes_unity_snorm8_vertex_colors(self):
        colors = _normalize_color_channel([[-128, -64, 0, 127]], 3)
        self.assertEqual(colors[0], (-1.0, -64.0 / 127.0, 0.0, 1.0))

    def test_rejects_unsupported_integer_vertex_color_format(self):
        with self.assertRaisesRegex(ValueError, "unsupported Unity vertex color format"):
            _normalize_color_channel([[1, 2, 3, 4]], 6)

    def test_reflects_z_in_transform_basis(self):
        source = [
            [1.0, 0.0, 0.0, 2.0],
            [0.0, 1.0, 0.0, 3.0],
            [0.0, 0.0, 1.0, 4.0],
            [0.0, 0.0, 0.0, 1.0],
        ]
        converted = _basis_convert(source)
        self.assertEqual(converted[0][3], 2.0)
        self.assertEqual(converted[1][3], 3.0)
        self.assertEqual(converted[2][3], -4.0)
        self.assertEqual(converted[2][2], 1.0)

    def test_decomposes_animation_joint_matrix_into_trs(self):
        matrix = [
            [0.0, -3.0, 0.0, 2.0],
            [2.0, 0.0, 0.0, 3.0],
            [0.0, 0.0, 4.0, 4.0],
            [0.0, 0.0, 0.0, 1.0],
        ]
        translation, rotation, scale = _matrix_to_trs(matrix)
        self.assertEqual(translation, [2.0, 3.0, 4.0])
        self.assertAlmostEqual(rotation[0], 0.0, places=6)
        self.assertAlmostEqual(rotation[1], 0.0, places=6)
        self.assertAlmostEqual(rotation[2], 2 ** -0.5, places=6)
        self.assertAlmostEqual(rotation[3], 2 ** -0.5, places=6)
        self.assertEqual(scale, [2.0, 3.0, 4.0])

    def test_rejects_sheared_animation_joint_matrix(self):
        matrix = [
            [1.0, 0.5, 0.0, 0.0],
            [0.0, 1.0, 0.0, 0.0],
            [0.0, 0.0, 1.0, 0.0],
            [0.0, 0.0, 0.0, 1.0],
        ]
        with self.assertRaisesRegex(ValueError, "contains shear"):
            _matrix_to_trs(matrix)

    def test_serializes_matrix_in_glb_column_major_order(self):
        matrix = [[float(row * 4 + column) for column in range(4)] for row in range(4)]
        self.assertEqual(_column_major(matrix), [
            0.0, 4.0, 8.0, 12.0,
            1.0, 5.0, 9.0, 13.0,
            2.0, 6.0, 10.0, 14.0,
            3.0, 7.0, 11.0, 15.0,
        ])

    def test_validates_skin_attributes_and_inverse_bind_matrices(self):
        gltf = {
            "asset": {"version": "2.0"},
            "scene": 0,
            "scenes": [{"nodes": [0]}],
            "nodes": [{"children": [1, 2]}, {"mesh": 0, "skin": 0}, {"name": "Root"}],
            "meshes": [{"primitives": [{"attributes": {
                "POSITION": 0, "JOINTS_0": 1, "WEIGHTS_0": 2
            }, "indices": 3, "mode": 4}]}],
            "skins": [{"joints": [2], "skeleton": 2, "inverseBindMatrices": 4}],
            "accessors": [
                {"count": 3, "componentType": 5126, "type": "VEC3"},
                {"count": 3, "componentType": 5123, "type": "VEC4"},
                {"count": 3, "componentType": 5126, "type": "VEC4"},
                {"count": 3, "componentType": 5123, "type": "SCALAR"},
                {"count": 1, "componentType": 5126, "type": "MAT4"},
            ],
        }
        glb = _glb_document(gltf, b"")
        result = _validate_glb(glb, expected_vertices=3, expected_joints=1)
        self.assertTrue(result["skin_attribute_counts_valid"])
        self.assertTrue(result["inverse_bind_matrix_count_valid"])

    def test_accepts_glb_skin_with_multiple_root_joint_nodes(self):
        gltf = {
            "asset": {"version": "2.0"},
            "scene": 0,
            "scenes": [{"nodes": [0]}],
            "nodes": [
                {"children": [1, 2, 3]},
                {"mesh": 0, "skin": 0},
                {"name": "RootA"},
                {"name": "RootB"},
            ],
            "meshes": [{"primitives": [{"attributes": {
                "POSITION": 0, "JOINTS_0": 1, "WEIGHTS_0": 2
            }, "indices": 3, "mode": 4}]}],
            "skins": [{"joints": [2, 3], "inverseBindMatrices": 4}],
            "accessors": [
                {"count": 3, "componentType": 5126, "type": "VEC3"},
                {"count": 3, "componentType": 5123, "type": "VEC4"},
                {"count": 3, "componentType": 5126, "type": "VEC4"},
                {"count": 3, "componentType": 5123, "type": "SCALAR"},
                {"count": 2, "componentType": 5126, "type": "MAT4"},
            ],
        }
        glb = _glb_document(gltf, b"")
        result = _validate_glb(glb, expected_vertices=3, expected_joints=2)
        self.assertEqual(result["joint_count"], 2)

    def test_rejects_skin_with_wrong_joint_count(self):
        gltf = {
            "asset": {"version": "2.0"},
            "scene": 0,
            "scenes": [{"nodes": [0]}],
            "nodes": [{"children": [1, 2]}, {"mesh": 0, "skin": 0}, {"name": "Root"}],
            "meshes": [{"primitives": [{"attributes": {
                "POSITION": 0, "JOINTS_0": 1, "WEIGHTS_0": 2
            }, "indices": 3, "mode": 4}]}],
            "skins": [{"joints": [2], "skeleton": 2, "inverseBindMatrices": 4}],
            "accessors": [
                {"count": 3, "componentType": 5126, "type": "VEC3"},
                {"count": 3, "componentType": 5123, "type": "VEC4"},
                {"count": 3, "componentType": 5126, "type": "VEC4"},
                {"count": 3, "componentType": 5123, "type": "SCALAR"},
                {"count": 1, "componentType": 5126, "type": "MAT4"},
            ],
        }
        glb = _glb_document(gltf, b"")
        with self.assertRaisesRegex(ValueError, "joint count"):
            _validate_glb(glb, expected_vertices=3, expected_joints=4)


if __name__ == "__main__":
    unittest.main()
