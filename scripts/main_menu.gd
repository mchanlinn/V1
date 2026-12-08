extends Control

const BG_PATH := "res://assets/main_background.png"
const LOGO_PATH := "res://assets/logo.png"
const BUTTON_NORMAL := "res://assets/button_normal.png"
const BUTTON_PRESSED := "res://assets/button_pressed.png"
const MUSIC_PATH := "res://audio/main_theme.mp3"

var page_stack: Array[String] = []
var panel: PanelContainer
var content: VBoxContainer
var music_player: AudioStreamPlayer

func _ready() -> void:
    _build_background()
    _build_menu_panel()
    _show_main_menu()
    _start_music()
    get_viewport().size_changed.connect(_layout_panel)

func _build_background() -> void:
    var bg := TextureRect.new()
    bg.texture = load(BG_PATH)
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(bg)

func _build_menu_panel() -> void:
    panel = PanelContainer.new()
    panel.name = "MenuPanel"
    panel.position = Vector2(52, 30)
    panel.size = Vector2(420, 804)
    panel.custom_minimum_size = Vector2(360, 0)
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.16, 0.055, 0.035, 0.96)
    style.border_color = Color(0.88, 0.62, 0.16)
    style.set_border_width_all(3)
    style.set_corner_radius_all(14)
    style.content_margin_left = 24
    style.content_margin_right = 24
    style.content_margin_top = 22
    style.content_margin_bottom = 20
    panel.add_theme_stylebox_override("panel", style)
    add_child(panel)

    var outer := VBoxContainer.new()
    outer.add_theme_constant_override("separation", 12)
    panel.add_child(outer)

    var logo := TextureRect.new()
    logo.texture = load(LOGO_PATH)
    logo.custom_minimum_size = Vector2(0, 190)
    logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    outer.add_child(logo)

    var tagline := Label.new()
    tagline.text = "Build your kingdom. Write your legend."
    tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    tagline.add_theme_font_size_override("font_size", 16)
    tagline.add_theme_color_override("font_color", Color(0.91, 0.82, 0.68))
    outer.add_child(tagline)

    var gap := Control.new()
    gap.custom_minimum_size.y = 8
    outer.add_child(gap)

    content = VBoxContainer.new()
    content.name = "MenuContent"
    content.add_theme_constant_override("separation", 10)
    outer.add_child(content)

    var version := Label.new()
    version.text = "PROTOTYPE v0.1"
    version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    version.add_theme_font_size_override("font_size", 10)
    version.add_theme_color_override("font_color", Color(0.78, 0.66, 0.34))
    outer.add_child(version)

func _layout_panel() -> void:
    if not is_instance_valid(panel):
        return
    var vp := get_viewport_rect().size
    var panel_w := clampf(vp.x * 0.27, 330.0, 440.0)
    panel.position = Vector2(maxf(18.0, vp.x * 0.035), maxf(18.0, vp.y * 0.035))
    panel.size = Vector2(panel_w, vp.y - panel.position.y * 2.0)

func _clear_content() -> void:
    for child in content.get_children():
        child.queue_free()

func _add_heading(text_value: String) -> void:
    var label := Label.new()
    label.text = text_value
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.add_theme_font_size_override("font_size", 25)
    label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.34))
    content.add_child(label)

func _add_menu_button(label_text: String, callback: Callable) -> void:
    var button := TextureButton.new()
    button.texture_normal = load(BUTTON_NORMAL)
    button.texture_pressed = load(BUTTON_PRESSED)
    button.texture_hover = load(BUTTON_PRESSED)
    button.texture_focused = load(BUTTON_NORMAL)
    button.stretch_mode = TextureButton.STRETCH_SCALE
    button.custom_minimum_size = Vector2(0, 62)
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    button.ignore_texture_size = true
    button.pressed.connect(callback)
    var label := Label.new()
    label.text = label_text
    label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    label.add_theme_font_size_override("font_size", 18)
    label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.78))
    label.add_theme_color_override("font_shadow_color", Color(0.12, 0.025, 0.01))
    label.add_theme_constant_override("shadow_offset_x", 1)
    label.add_theme_constant_override("shadow_offset_y", 2)
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    button.add_child(label)
    content.add_child(button)

func _add_back_button() -> void:
    _add_menu_button("BACK", _show_main_menu)

func _show_main_menu() -> void:
    page_stack.clear()
    _clear_content()
    _add_menu_button("⚔   SINGLE PLAYER", _show_single_player)
    _add_menu_button("◎   MULTIPLAYER", _show_multiplayer)
    _add_menu_button("⚙   SETTINGS", _show_settings)
    _add_menu_button("✥   MODS", _show_mods)
    _add_menu_button("ⓘ   ABOUT", _show_about)

func _show_single_player() -> void:
    _clear_content()
    _add_heading("SINGLE PLAYER")
    _add_menu_button("SKIRMISH", func(): get_tree().change_scene_to_file("res://scenes/skirmish.tscn"))
    _add_menu_button("TUTORIAL", func(): _show_notice("TUTORIAL", "The guided training missions are being prepared. Tutorial lessons will be added in a future update."))
    _add_menu_button("CONTINUE", func(): _show_notice("CONTINUE", "No saved match is available yet."))
    _add_back_button()

func _show_multiplayer() -> void:
    _show_notice("MULTIPLAYER", "Coming soon!")

func _show_settings() -> void:
    _clear_content()
    _add_heading("SETTINGS")
    var music_label := Label.new()
    music_label.text = "MUSIC VOLUME"
    music_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    content.add_child(music_label)
    var music_slider := HSlider.new()
    music_slider.min_value = 0
    music_slider.max_value = 1
    music_slider.step = 0.05
    music_slider.value = 0.7
    music_slider.value_changed.connect(func(v): if is_instance_valid(music_player): music_player.volume_db = linear_to_db(maxf(v, 0.001)))
    content.add_child(music_slider)
    var fullscreen := CheckButton.new()
    fullscreen.text = "FULLSCREEN"
    fullscreen.toggled.connect(func(enabled): get_window().mode = Window.MODE_FULLSCREEN if enabled else Window.MODE_WINDOWED)
    content.add_child(fullscreen)
    _add_back_button()

func _show_mods() -> void:
    _clear_content()
    _add_heading("MAPS & MODS")
    _add_menu_button("MAP MANAGER", func(): get_tree().change_scene_to_file("res://scenes/map_manager.tscn"))
    _add_menu_button("IMPORT MAPS", func(): get_tree().change_scene_to_file("res://scenes/map_manager.tscn"))
    _add_menu_button("MAP EDITOR", func(): MapSession.selected_path = ""; get_tree().change_scene_to_file("res://scenes/map_editor.tscn"))
    _add_menu_button("MOD FILES", func(): _show_notice("MOD FILES", "Place mod folders in user://mods. Mod loading will be added in a later update."))
    _add_back_button()

func _show_about() -> void:
    _show_notice("ABOUT", "BURMA: LAST KINGS\n\nA kingdom-building strategy game inspired by the history and culture of Myanmar.\n\nPrototype v0.1")

func _show_notice(title_text: String, body_text: String) -> void:
    _clear_content()
    _add_heading(title_text)
    var body := Label.new()
    body.text = body_text
    body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    body.custom_minimum_size = Vector2(0, 115)
    body.add_theme_font_size_override("font_size", 16)
    body.add_theme_color_override("font_color", Color(0.94, 0.86, 0.73))
    content.add_child(body)
    _add_back_button()

func _start_music() -> void:
    music_player = AudioStreamPlayer.new()
    music_player.name = "MainMenuTheme"
    music_player.volume_db = -4.0
    add_child(music_player)
    if ResourceLoader.exists(MUSIC_PATH):
        var stream = load(MUSIC_PATH)
        if stream is AudioStream:
            music_player.stream = stream
            music_player.finished.connect(func(): music_player.play())
            music_player.play()
