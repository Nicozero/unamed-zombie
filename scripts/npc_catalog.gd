extends RefCounted
class_name NpcCatalog

const NPC_CONFIG_PATH := "res://data/NpcCfg.xml"
static var npc_configs: Dictionary = {}

static func load_all() -> void:
	npc_configs.clear()
	var parser := XMLParser.new()
	if parser.open(NPC_CONFIG_PATH) != OK:
		push_error("Unable to open source NPC config: " + NPC_CONFIG_PATH)
		return
	while parser.read() == OK:
		if parser.get_node_type() != XMLParser.NODE_ELEMENT or parser.get_node_name() != "NPC":
			continue
		var npc_name := parser.get_named_attribute_value_safe("name")
		if npc_name.is_empty():
			continue
		npc_configs[npc_name] = {
			"name": npc_name,
			"move_speed": parser.get_named_attribute_value_safe("walkSpeed").to_float(),
			"hp_ratio": parser.get_named_attribute_value_safe("hpRatio").to_float()
		}

static func get_npc_config(npc_name: String) -> Dictionary:
	return npc_configs.get(npc_name, {}).duplicate(true)
