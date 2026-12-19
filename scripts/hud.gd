extends CanvasLayer

var status_label: Label
var message_label: Label
var message_timer := 0.0
var boss_label: Label
var boss_health_bar: ProgressBar
var objective_label: Label

func _ready() -> void:
    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(root)

    status_label = Label.new()
    status_label.position = Vector2(24, 20)
    status_label.add_theme_font_size_override("font_size", 22)
    status_label.add_theme_color_override("font_color", Color(0.9, 0.95, 0.9))
    root.add_child(status_label)

    var crosshair := Label.new()
    crosshair.text = "+"
    crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    crosshair.position = Vector2(-8, -18)
    crosshair.add_theme_font_size_override("font_size", 28)
    crosshair.add_theme_color_override("font_color", Color.WHITE)
    root.add_child(crosshair)

    message_label = Label.new()
    message_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
    message_label.position = Vector2(-180, 80)
    message_label.size = Vector2(360, 60)
    message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    message_label.add_theme_font_size_override("font_size", 30)
    message_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.28))
    root.add_child(message_label)

    boss_label = Label.new()
    boss_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
    boss_label.position = Vector2(-180, 145)
    boss_label.size = Vector2(360, 28)
    boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    boss_label.add_theme_font_size_override("font_size", 18)
    boss_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.3))
    boss_label.visible = false
    root.add_child(boss_label)

    boss_health_bar = ProgressBar.new()
    boss_health_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
    boss_health_bar.position = Vector2(-180, 175)
    boss_health_bar.size = Vector2(360, 14)
    boss_health_bar.show_percentage = false
    boss_health_bar.visible = false
    root.add_child(boss_health_bar)

    objective_label = Label.new()
    objective_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
    objective_label.position = Vector2(-250, 205)
    objective_label.size = Vector2(500, 34)
    objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    objective_label.add_theme_font_size_override("font_size", 17)
    objective_label.add_theme_color_override("font_color", Color(0.72, 0.92, 0.78))
    root.add_child(objective_label)

    var help := Label.new()
    help.text = "WASD move • Mouse aim • LMB fire • F skill • U skill • L avatar level • H HP • J damage • K armor • R reload • B buy weapon • 1-9 equip • V shop ammo • N battle ammo • O weapon damage • P fire rate • C magazine • X range • Z accuracy • E rescue/extract • ESC cursor"
    help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    help.position.y = -34
    help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    help.add_theme_font_size_override("font_size", 15)
    help.add_theme_color_override("font_color", Color(0.8, 0.84, 0.82))
    root.add_child(help)

func _process(delta: float) -> void:
    if message_timer > 0.0:
        message_timer -= delta
        if message_timer <= 0.0:
            message_label.text = ""

func update_status(wave: int, kills: int, alive: int, hp: float, ammo: int, reserve: int, weapon: String, cash: int, weapon_slots: int, skill_name: String = "", skill_level: int = 1, skill_max_level: int = 20, skill_cooldown: float = 0.0, avatar_hp_level: int = 1, avatar_damage_level: int = 1, avatar_armor_level: int = 1, avatar_level: int = 1, combo_tier: int = 0, combo_value: float = 0.0, combo_limit: float = 10.0, vouchers: int = 0, crystals: int = 0) -> void:
    var skill_state := "READY" if skill_cooldown <= 0.0 else "%.1fs" % skill_cooldown
    status_label.text = "WAVE %02d    KILLS %03d    ZOMBIES %02d    CASH $%d  V %d  C %d\nHP %03d    %s    AMMO %03d / %03d    OWNED %d\nSKILL %s  LV %02d/%02d  %s\nAVATAR LV %02d  HP %02d  DMG %02d  ARM %02d\nCOMBO %s  %05.1f / %02.0f" % [wave, kills, alive, cash, vouchers, crystals, int(hp), weapon, ammo, reserve, weapon_slots, skill_name.to_upper(), skill_level, skill_max_level, skill_state, avatar_level, avatar_hp_level, avatar_damage_level, avatar_armor_level, ["NONE", "FAST", "STRONG", "SUPER"][clampi(combo_tier, 0, 3)], combo_value, combo_limit]

func update_boss_status(boss: Node) -> void:
    var has_boss := is_instance_valid(boss)
    boss_label.visible = has_boss
    boss_health_bar.visible = has_boss
    if has_boss:
        boss_label.text = str(boss.enemy_type).to_upper()
        boss_health_bar.max_value = maxf(1.0, float(boss.max_health))
        boss_health_bar.value = maxf(0.0, float(boss.health))

func show_message(value: String) -> void:
    message_label.text = value
    message_timer = 2.5

func update_objective(value: String) -> void:
    objective_label.text = value
