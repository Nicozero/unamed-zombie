import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))

from unity_skinned_mesh_pilot import (
    _decode_streams, _matrix_inverse, _matrix_multiply, _parse_bind_poses, _parse_skin, _trs_matrix,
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


    def test_transform_trs_and_matrix_inverse_round_trip(self):
        matrix = _trs_matrix([3.0, -2.0, 5.0], [0.0, 0.0, 0.0, 1.0], [2.0, 3.0, 4.0])
        identity = _matrix_multiply(matrix, _matrix_inverse(matrix))
        for row in range(4):
            for column in range(4):
                self.assertAlmostEqual(identity[row][column], 1.0 if row == column else 0.0, places=7)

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
