class_name UnityAssetRegistry
extends RefCounted

const DEFAULT_MANIFEST_PATH := "res://assets/unity_import/unity_asset_manifest.json"
const IMPORT_ROOT := "res://assets/unity_import/"

var _manifest: Dictionary = {}
var _guid_to_source: Dictionary = {}
var _source_to_resource: Dictionary = {}
var _unresolved_guids: Array = []

func _init(manifest_path: String = DEFAULT_MANIFEST_PATH) -> void:
    if not FileAccess.file_exists(manifest_path):
        return
    var file := FileAccess.open(manifest_path, FileAccess.READ)
    if file == null:
        return
    var parsed: Variant = JSON.parse_string(file.get_as_text())
    if not parsed is Dictionary:
        return
    _manifest = parsed
    _guid_to_source = _manifest.get("guid_to_source", {})
    _unresolved_guids = _manifest.get("unresolved_guids", []).duplicate()
    for entry in _manifest.get("assets", []):
        if not entry is Dictionary:
            continue
        var source_path := str(entry.get("source", ""))
        var destination_path := str(entry.get("destination", ""))
        if source_path.is_empty() or destination_path.is_empty():
            continue
        _source_to_resource[source_path] = IMPORT_ROOT + destination_path

func get_source_path(guid: String) -> String:
    return str(_guid_to_source.get(guid.to_lower(), ""))

func get_path_for_guid(guid: String) -> String:
    var source_path := get_source_path(guid)
    if source_path.is_empty():
        return ""
    return str(_source_to_resource.get(source_path, ""))

func get_path_for_source(source_path: String) -> String:
    return str(_source_to_resource.get(source_path, ""))

func has_guid(guid: String) -> bool:
    return not get_path_for_guid(guid).is_empty()

func load_asset(guid: String) -> Resource:
    var path := get_path_for_guid(guid)
    if path.is_empty() or not ResourceLoader.exists(path):
        return null
    return ResourceLoader.load(path)

func get_unresolved_guids() -> Array:
    return _unresolved_guids.duplicate()
