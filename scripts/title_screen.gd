extends Control

const COVER_TEXTURE := "res://assets/unity_import/Assets/Resources/tui/textures/GameCoverUI_1024.png"
const MENU_MUSIC := "res://assets/unity_import/Assets/AudioClip/Menu.mp3"
const GAME_SCENE := "res://scenes/main.tscn"
const COVER_GUID := "4e947d5f407caae43b5c5f15df885161"
const MENU_MUSIC_GUID := "a6a44295d6159024e94e5289632b34eb"

var asset_registry: UnityAssetRegistry

var options_panel: PanelContainer
var menu_music: AudioStreamPlayer

func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    asset_registry = UnityAssetRegistry.new()

    var background := TextureRect.new()
    background.name = "Background"
    background.texture = asset_registry.load_asset(COVER_GUID) as Texture2D
    if background.texture == null:
        background.texture = load(COVER_TEXTURE)
    background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    background.stretch_mode = TextureRect.STRETCH_SCALE
    add_child(background)

    var shade := ColorRect.new()
    shade.name = "BackgroundShade"
    shade.color = Color(0.0, 0.0, 0.0, 0.18)
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(shade)

    menu_music = AudioStreamPlayer.new()
    menu_music.name = "MenuMusic"
    menu_music.stream = asset_registry.load_asset(MENU_MUSIC_GUID) as AudioStream
    if menu_music.stream == null:
        menu_music.stream = load(MENU_MUSIC)
    if menu_music.stream is AudioStreamMP3:
        (menu_music.stream as AudioStreamMP3).loop = true
    add_child(menu_music)
    menu_music.play()

    var menu_panel := PanelContainer.new()
    menu_panel.name = "MenuPanel"
    menu_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    menu_panel.position = Vector2(-185.0, 65.0)
    menu_panel.size = Vector2(370.0, 290.0)
    menu_panel.add_theme_stylebox_override("panel", _make_panel_style())
    add_child(menu_panel)

    var menu_layout := VBoxContainer.new()
    menu_layout.name = "MenuLayout"
    menu_layout.add_theme_constant_override("separation", 14)
    menu_panel.add_child(menu_layout)

    var menu_title := Label.new()
    menu_title.text = "SURVIVOR OPERATIONS"
    menu_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    menu_title.add_theme_font_size_override("font_size", 22)
    menu_title.add_theme_color_override("font_color", Color(0.55, 1.0, 0.35))
    menu_layout.add_child(menu_title)

    menu_layout.add_child(_make_button("START GAME", "StartButton", Callable(self, "_on_start_pressed")))
    menu_layout.add_child(_make_button("OPTIONS", "OptionsButton", Callable(self, "_on_options_pressed")))
    menu_layout.add_child(_make_button("QUIT", "QuitButton", Callable(self, "_on_quit_pressed")))

    options_panel = PanelContainer.new()
    options_panel.name = "OptionsPanel"
    options_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    options_panel.position = Vector2(-310.0, -170.0)
    options_panel.size = Vector2(620.0, 340.0)
    options_panel.visible = false
    options_panel.add_theme_stylebox_override("panel", _make_panel_style())
    add_child(options_panel)

    var options_layout := VBoxContainer.new()
    options_layout.name = "OptionsLayout"
    options_layout.add_theme_constant_override("separation", 18)
    options_panel.add_child(options_layout)

    var options_title := Label.new()
    options_title.text = "FIELD CONTROLS"
    options_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    options_title.add_theme_font_size_override("font_size", 28)
    options_title.add_theme_color_override("font_color", Color(0.55, 1.0, 0.35))
    options_layout.add_child(options_title)

    var controls := Label.new()
    controls.text = "WASD  Move\nMouse  Aim\nLeft Mouse  Fire\nR  Reload\nF  Character skill\nE  Rescue / extract\n1–9  Equip weapon\nESC  Release cursor"
    controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    controls.add_theme_font_size_override("font_size", 20)
    controls.add_theme_color_override("font_color", Color(0.9, 0.96, 0.86))
    options_layout.add_child(controls)

    options_layout.add_child(_make_button("BACK", "BackButton", Callable(self, "_on_back_pressed")))

func _make_panel_style() -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.005, 0.045, 0.012, 0.88)
    style.border_color = Color(0.16, 0.95, 0.08, 0.95)
    style.set_border_width_all(3)
    style.set_corner_radius_all(12)
    style.content_margin_left = 24.0
    style.content_margin_right = 24.0
    style.content_margin_top = 20.0
    style.content_margin_bottom = 20.0
    return style

func _make_button(label_text: String, node_name: String, callback: Callable) -> Button:
    var button := Button.new()
    button.name = node_name
    button.text = label_text
    button.custom_minimum_size = Vector2(300.0, 58.0)
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    button.add_theme_font_size_override("font_size", 23)
    button.add_theme_color_override("font_color", Color(0.88, 1.0, 0.78))
    button.add_theme_color_override("font_hover_color", Color.WHITE)

    var normal := StyleBoxFlat.new()
    normal.bg_color = Color(0.015, 0.16, 0.025, 0.96)
    normal.border_color = Color(0.15, 0.95, 0.08)
    normal.set_border_width_all(2)
    normal.set_corner_radius_all(8)

    var hover := normal.duplicate() as StyleBoxFlat
    hover.bg_color = Color(0.04, 0.32, 0.04, 0.98)
    hover.border_color = Color(0.55, 1.0, 0.25)

    var pressed := normal.duplicate() as StyleBoxFlat
    pressed.bg_color = Color(0.08, 0.22, 0.03, 1.0)

    button.add_theme_stylebox_override("normal", normal)
    button.add_theme_stylebox_override("hover", hover)
    button.add_theme_stylebox_override("pressed", pressed)
    button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
    button.pressed.connect(callback)
    return button

func _on_start_pressed() -> void:
    if is_instance_valid(menu_music):
        menu_music.stop()
    get_tree().change_scene_to_file(GAME_SCENE)

func _on_options_pressed() -> void:
    options_panel.visible = true

func _on_back_pressed() -> void:
    options_panel.visible = false

func _on_quit_pressed() -> void:
    get_tree().quit()
