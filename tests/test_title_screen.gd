extends SceneTree

const TitleScreenScript = preload("res://scripts/title_screen.gd")

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var screen := Control.new()
    screen.set_script(TitleScreenScript)
    root.add_child(screen)

    var background := screen.get_node_or_null("Background") as TextureRect
    var music := screen.get_node_or_null("MenuMusic") as AudioStreamPlayer
    var start_button := screen.get_node_or_null("MenuPanel/MenuLayout/StartButton") as Button
    var options_button := screen.get_node_or_null("MenuPanel/MenuLayout/OptionsButton") as Button
    var quit_button := screen.get_node_or_null("MenuPanel/MenuLayout/QuitButton") as Button
    var options_panel := screen.get_node_or_null("OptionsPanel") as PanelContainer
    var back_button := screen.get_node_or_null("OptionsPanel/OptionsLayout/BackButton") as Button

    if background == null or background.texture == null:
        push_error("Title screen must load the imported GameCoverUI texture.")
        quit(1)
        return
    if music == null or music.stream == null:
        push_error("Title screen must load the imported Menu.mp3 soundtrack.")
        quit(1)
        return
    if start_button == null or options_button == null or quit_button == null or back_button == null:
        push_error("Title screen must expose Start, Options, Quit, and Back controls.")
        quit(1)
        return
    if not start_button.pressed.is_connected(Callable(screen, "_on_start_pressed")):
        push_error("Start button must be connected to gameplay scene launch.")
        quit(1)
        return

    screen.call("_on_options_pressed")
    if not options_panel.visible:
        push_error("Options button must open the controls panel.")
        quit(1)
        return
    screen.call("_on_back_pressed")
    if options_panel.visible:
        push_error("Back button must close the controls panel.")
        quit(1)
        return

    print("Title screen checks passed: source cover, menu music, and navigation controls.")
    screen.queue_free()
    quit(0)
