import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))

from unity_skinned_mesh_pilot import (
    _audit_bind_pose_matrices, _audit_rest_pose_deformation, _decode_streams, _matrix_inverse, _matrix_multiply, _parse_bind_poses, _parse_skin, _trs_matrix,
)


class SkinnedMeshPilotTests(unittest.TestCase):
    def test_decodes_independent_vertex_streams(self):
        # Two vertices: stream 0 is position+normal (24 bytes); stream 1 is UV (8 bytes).
        import struct
        stream0 = struct.pack("<12f", *range(12))
        stream1 = struct.pack("<4f", 0.1, 0.2, 0.3, 0.4)
        payload = (stream0 + stream1).hex()
        text = f"""  m_VertexData:
    m_VertexCount: 2
    m_Channels:
    - stream: 0
      offset: 0
      format: 0
      dimension: 3
    - stream: 0
      offset: 12
      format: 0
      dimension: 3
    - stream: 1
      offset: 0
      format: 0
      dimension: 2
    m_DataSize: {len(bytes.fromhex(payload))}
    _typelessdata: {payload}
  m_IndexFormat: 0
"""
        decoded = _decode_streams(text)
        self.assertEqual(decoded["vertex_count"], 2)
        self.assertEqual(decoded["streams"], [
            {"stream": 0, "stride": 24, "byte_length": 48, "base_offset": 0},
            {"stream": 1, "stride": 8, "byte_length": 16, "base_offset": 48},
        ])
        self.assertAlmostEqual(decoded["decoded_channels"]["2"][1][0], 0.3, places=6)
        self.assertAlmostEqual(decoded["decoded_channels"]["2"][1][1], 0.4, places=6)

    def test_aligns_second_vertex_stream_to_sixteen_byte_boundary(self):
        # 23 * 40 bytes in stream 0 ends at 920; Unity aligns stream 1 to 928.
        payload = bytes(1388)
        text = f"""  m_VertexData:
    m_VertexCount: 23
    m_Channels:
    - stream: 0
      offset: 0
      format: 0
      dimension: 3
    - stream: 0
      offset: 12
      format: 0
      dimension: 3
    - stream: 1
      offset: 0
      format: 2
      dimension: 4
    - stream: 1
      offset: 4
      format: 0
      dimension: 2
    - stream: 1
      offset: 12
      format: 0
      dimension: 2
    - stream: 0
      offset: 0
      format: 0
      dimension: 0
    - stream: 0
      offset: 0
      format: 0
      dimension: 0
    - stream: 0
      offset: 24
      format: 0
      dimension: 4
    m_DataSize: {len(payload)}
    _typelessdata: {payload.hex()}
"""
        decoded = _decode_streams(text)
        self.assertEqual(decoded["streams"], [
            {"stream": 0, "stride": 40, "byte_length": 920, "base_offset": 0},
            {"stream": 1, "stride": 20, "byte_length": 460, "base_offset": 928},
        ])
        self.assertEqual(decoded["payload_bytes"], 1388)
        self.assertEqual(decoded["decoded_channels"]["3"][0], [0.0, 0.0])

    def test_rejects_skin_weight_sum_that_is_not_one(self):
        record = """  m_Skin:
  - weight[0]: 0.5
    weight[1]: 0
    weight[2]: 0
    weight[3]: 0
    boneIndex[0]: 0
    boneIndex[1]: 0
    boneIndex[2]: 0
    boneIndex[3]: 0
"""
        with self.assertRaisesRegex(ValueError, "not 1"):
            _parse_skin(record, 1, 1)



    def test_audits_bind_pose_against_renderer_and_joint_globals(self):
        prefab = """--- !u!1 &1
GameObject:
  m_Name: Mesh
--- !u!4 &2
Transform:
  m_GameObject: {fileID: 1}
  m_LocalPosition: {x: 2, y: 0, z: 0}
  m_LocalRotation: {x: 0, y: 0, z: 0, w: 1}
  m_LocalScale: {x: 1, y: 1, z: 1}
  m_Father: {fileID: 0}
--- !u!1 &3
GameObject:
  m_Name: Bone
--- !u!4 &4
Transform:
  m_GameObject: {fileID: 3}
  m_LocalPosition: {x: 1, y: 0, z: 0}
  m_LocalRotation: {x: 0, y: 0, z: 0, w: 1}
  m_LocalScale: {x: 1, y: 1, z: 1}
  m_Father: {fileID: 0}
--- !u!137 &5
SkinnedMeshRenderer:
  m_GameObject: {fileID: 1}
"""
        bind_pose = [[1.0, 0.0, 0.0, 1.0],
                     [0.0, 1.0, 0.0, 0.0],
                     [0.0, 0.0, 1.0, 0.0],
                     [0.0, 0.0, 0.0, 1.0]]
        result = _audit_bind_pose_matrices(prefab, "5", ["4"], [sum(bind_pose, [])])
        self.assertTrue(result["matches_inverse_joint_global_times_mesh_global"])
        self.assertAlmostEqual(result["max_abs_error"], 0.0, places=7)

    def test_bind_pose_tolerance_is_explicit_and_reported(self):
        prefab = """--- !u!1 &1
GameObject:
  m_Name: Mesh
--- !u!4 &2
Transform:
  m_GameObject: {fileID: 1}
  m_LocalPosition: {x: 2, y: 0, z: 0}
  m_LocalRotation: {x: 0, y: 0, z: 0, w: 1}
  m_LocalScale: {x: 1, y: 1, z: 1}
  m_Father: {fileID: 0}
--- !u!1 &3
GameObject:
  m_Name: Bone
--- !u!4 &4
Transform:
  m_GameObject: {fileID: 3}
  m_LocalPosition: {x: 1, y: 0, z: 0}
  m_LocalRotation: {x: 0, y: 0, z: 0, w: 1}
  m_LocalScale: {x: 1, y: 1, z: 1}
  m_Father: {fileID: 0}
--- !u!137 &5
SkinnedMeshRenderer:
  m_GameObject: {fileID: 1}
"""
        slightly_rounded_bind_pose = [
            1.0, 0.0, 0.0, 1.0005,
            0.0, 1.0, 0.0, 0.0,
            0.0, 0.0, 1.0, 0.0,
            0.0, 0.0, 0.0, 1.0,
        ]
        strict = _audit_bind_pose_matrices(
            prefab, "5", ["4"], [slightly_rounded_bind_pose]
        )
        tolerant = _audit_bind_pose_matrices(
            prefab, "5", ["4"], [slightly_rounded_bind_pose], tolerance=0.001
        )
        self.assertFalse(strict["matches_inverse_joint_global_times_mesh_global"])
        self.assertTrue(tolerant["matches_inverse_joint_global_times_mesh_global"])
        self.assertEqual(tolerant["acceptance_tolerance"], 0.001)

    def test_rejects_out_of_range_joint_even_when_its_weight_is_zero(self):
        record = """  m_Skin:
  - weight[0]: 1
    weight[1]: 0
    weight[2]: 0
    weight[3]: 0
    boneIndex[0]: 0
    boneIndex[1]: 9
    boneIndex[2]: 0
    boneIndex[3]: 0
"""
        with self.assertRaisesRegex(ValueError, "outside renderer bone order"):
            _parse_skin(record, 1, 1)

    def test_normalizes_rounded_unity_transform_quaternion(self):
        position = [1.0, 2.0, 3.0]
        scale = [1.0, 1.0, 1.0]
        rounded = [0.0, 0.707106, 0.0, 0.707106]
        exact = [0.0, 2 ** -0.5, 0.0, 2 ** -0.5]
        normalized_matrix = _trs_matrix(position, rounded, scale)
        exact_matrix = _trs_matrix(position, exact, scale)
        for row in range(4):
            for column in range(4):
                self.assertAlmostEqual(normalized_matrix[row][column], exact_matrix[row][column], places=12)

    def test_rejects_zero_length_transform_quaternion(self):
        with self.assertRaisesRegex(ValueError, "zero-length local rotation"):
            _trs_matrix([0.0, 0.0, 0.0], [0.0, 0.0, 0.0, 0.0], [1.0, 1.0, 1.0])

    def test_transform_trs_and_matrix_inverse_round_trip(self):
        matrix = _trs_matrix([3.0, -2.0, 5.0], [0.0, 0.0, 0.0, 1.0], [2.0, 3.0, 4.0])
        identity = _matrix_multiply(matrix, _matrix_inverse(matrix))
        for row in range(4):
            for column in range(4):
                self.assertAlmostEqual(identity[row][column], 1.0 if row == column else 0.0, places=7)

    def test_audits_weighted_rest_pose_vertex_displacement(self):
        identity = [
            [1.0, 0.0, 0.0, 0.0],
            [0.0, 1.0, 0.0, 0.0],
            [0.0, 0.0, 1.0, 0.0],
            [0.0, 0.0, 0.0, 1.0],
        ]
        skin = {
            "weights": [[1.0, 0.0, 0.0, 0.0], [1.0, 0.0, 0.0, 0.0]],
            "joint_indices": [[0, 0, 0, 0], [0, 0, 0, 0]],
        }
        exact = _audit_rest_pose_deformation(
            [[0.0, 0.0, 0.0], [1.0, 2.0, 3.0]],
            skin, [[value for row in identity for value in row]],
            [identity], identity,
        )
        self.assertAlmostEqual(exact["max_displacement_units"], 0.0, places=8)
        self.assertAlmostEqual(exact["rms_displacement_units"], 0.0, places=8)

        offset_bind_pose = [row[:] for row in identity]
        offset_bind_pose[0][3] = 0.001
        offset = _audit_rest_pose_deformation(
            [[0.0, 0.0, 0.0], [1.0, 2.0, 3.0]],
            skin, [[value for row in offset_bind_pose for value in row]],
            [identity], identity,
        )
        self.assertAlmostEqual(offset["max_displacement_units"], 0.001, places=7)
        self.assertEqual(offset["max_displacement_vertex"], 0)

    def test_parses_all_sixteen_bind_pose_fields_including_e00(self):
        fields = "\n".join(
            f"    e{row}{col}: {1 if row == col else 0}"
            for row in range(4) for col in range(4)
        )
        text = "  m_BindPose:\n  - e00: 1\n" + "\n".join(
            f"    e{row}{col}: {1 if row == col else 0}"
            for row in range(4) for col in range(4) if (row, col) != (0, 0)
        ) + "\n  m_Skin:\n"
        matrices = _parse_bind_poses(text)
        self.assertEqual(len(matrices), 1)
        self.assertEqual(matrices[0], [1.0, 0.0, 0.0, 0.0,
                                       0.0, 1.0, 0.0, 0.0,
                                       0.0, 0.0, 1.0, 0.0,
                                       0.0, 0.0, 0.0, 1.0])


if __name__ == "__main__":
    unittest.main()
