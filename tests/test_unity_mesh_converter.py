import json
import struct
import unittest

from tools.unity_mesh_to_gltf import convert_mesh_text


def make_fixture(skinned: bool = False, include_index_format: bool = True, include_base_vertex: bool = True) -> str:
    vertices = [
        (0.0, 0.0, 0.0, 0.0, 0.0, 1.0, (255, 255, 255, 255), 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 1.0),
        (1.0, 0.0, 0.0, 0.0, 0.0, 1.0, (255, 0, 0, 255), 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 1.0),
        (0.0, 1.0, 1.0, 0.0, 0.0, 1.0, (0, 255, 0, 255), 0.0, 1.0, 0.0, 0.0, 1.0, 0.0, 0.0, 1.0),
    ]
    vertex_bytes = b"".join(
        struct.pack("<6f4B8f", *vertex[:6], *vertex[6], *vertex[7:])
        for vertex in vertices
    )
    index_bytes = struct.pack("<3H", 0, 1, 2)
    skin = "\n  - {weight: 1}" if skinned else " []"
    bind_pose = "\n  - {matrix: 1}" if skinned else " []"
    base_vertex = "    baseVertex: 0\n" if include_base_vertex else ""
    return f"""%YAML 1.1
Mesh:
  m_Name: TestTriangle
  m_SubMeshes:
  - serializedVersion: 2
    firstByte: 0
    indexCount: 3
    topology: 0
{base_vertex}    firstVertex: 0
    vertexCount: 3
  m_Shapes: {{}}
  {"m_IndexFormat: 0" if include_index_format else ""}
  m_IndexBuffer: {index_bytes.hex()}
  m_Skin:{skin}
  m_BindPose:{bind_pose}
  m_VertexData:
    m_VertexCount: 3
    m_Channels:
    - stream: 0
      offset: 0
      format: 0
      dimension: 3
    - stream: 0
      offset: 12
      format: 0
      dimension: 3
    - stream: 0
      offset: 24
      format: 2
      dimension: 4
    - stream: 0
      offset: 28
      format: 0
      dimension: 2
    - stream: 0
      offset: 36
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
      offset: 44
      format: 0
      dimension: 4
    m_DataSize: {len(vertex_bytes)}
    _typelessdata: {vertex_bytes.hex()}
"""


class UnityMeshConverterTests(unittest.TestCase):
    def test_converts_static_mesh_to_glb(self):
        glb, metadata = convert_mesh_text(make_fixture())
        self.assertIsNotNone(glb)
        self.assertEqual(metadata["vertices"], 3)
        self.assertEqual(metadata["primitives"], 1)
        self.assertEqual(metadata["triangles"], 1)
        self.assertEqual(glb[:4], b"glTF")
        magic, version, total_length = struct.unpack("<4sII", glb[:12])
        self.assertEqual(magic, b"glTF")
        self.assertEqual(version, 2)
        self.assertEqual(total_length, len(glb))
        json_length, chunk_type = struct.unpack("<I4s", glb[12:20])
        self.assertEqual(chunk_type, b"JSON")
        document = json.loads(glb[20:20 + json_length].decode("utf-8").rstrip())
        self.assertEqual(document["asset"]["version"], "2.0")
        self.assertIn("POSITION", document["meshes"][0]["primitives"][0]["attributes"])
        self.assertIn("NORMAL", document["meshes"][0]["primitives"][0]["attributes"])
        self.assertIn("COLOR_0", document["meshes"][0]["primitives"][0]["attributes"])
        self.assertIn("TEXCOORD_0", document["meshes"][0]["primitives"][0]["attributes"])
        color_accessor = document["accessors"][
            document["meshes"][0]["primitives"][0]["attributes"]["COLOR_0"]
        ]
        self.assertEqual(color_accessor["componentType"], 5126)
        self.assertEqual(color_accessor["type"], "VEC4")
        color_view = document["bufferViews"][color_accessor["bufferView"]]
        binary_offset = 20 + json_length + 8
        first_color = struct.unpack_from(
            "<4f", glb, binary_offset + color_view["byteOffset"] + color_accessor.get("byteOffset", 0)
        )
        self.assertEqual(first_color, (1.0, 1.0, 1.0, 1.0))

    def test_merges_multiple_triangle_submeshes_into_one_godot_surface(self):
        source = make_fixture()
        old_submesh = """  m_SubMeshes:
  - serializedVersion: 2
    firstByte: 0
    indexCount: 3
    topology: 0
    baseVertex: 0
    firstVertex: 0
    vertexCount: 3
"""
        two_submeshes = """  m_SubMeshes:
  - serializedVersion: 2
    firstByte: 0
    indexCount: 3
    topology: 0
    baseVertex: 0
    firstVertex: 0
    vertexCount: 3
  - serializedVersion: 2
    firstByte: 6
    indexCount: 3
    topology: 0
    baseVertex: 0
    firstVertex: 0
    vertexCount: 3
"""
        source = source.replace(old_submesh, two_submeshes)
        six_indices = struct.pack("<6H", 0, 1, 2, 0, 2, 1).hex()
        source = source.replace(struct.pack("<3H", 0, 1, 2).hex(), six_indices)

        glb, metadata = convert_mesh_text(source)
        self.assertIsNotNone(glb, metadata)
        self.assertEqual(metadata["source_submeshes"], 2)
        self.assertEqual(metadata["triangle_submeshes"], 2)
        self.assertEqual(metadata["primitives"], 1)
        self.assertEqual(metadata["triangles"], 2)

    def test_uses_legacy_uint16_default_when_index_format_is_omitted(self):
        glb, metadata = convert_mesh_text(make_fixture(include_index_format=False))
        self.assertIsNotNone(glb, metadata)
        self.assertEqual(metadata["triangles"], 1)

    def test_uses_legacy_submesh_base_vertex_default_when_omitted(self):
        glb, metadata = convert_mesh_text(
            make_fixture(include_index_format=False, include_base_vertex=False)
        )
        self.assertIsNotNone(glb, metadata)
        self.assertEqual(metadata["triangles"], 1)

    def test_refuses_skinned_mesh_until_skinning_is_supported(self):
        glb, metadata = convert_mesh_text(make_fixture(skinned=True))
        self.assertIsNone(glb)
        self.assertIn("skinned mesh", metadata["skipped"])

    def test_rejects_missing_vertex_data(self):
        glb, metadata = convert_mesh_text("Mesh:\n  m_VertexCount: 3\n  m_IndexFormat: 0\n")
        self.assertIsNone(glb)
        self.assertIn("vertex channels", metadata["skipped"])


if __name__ == "__main__":
    unittest.main()
