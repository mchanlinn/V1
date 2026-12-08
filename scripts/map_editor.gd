extends Control

const MAP_DIR := "user://maps"
const AUTO_SAVE_SECONDS := 30.0
const GOLD := Color("#e0b45c")
const CREAM := Color("#ead9b5")
const PANEL := Color("#28180f")
const TERRAIN_ITEMS := ["Grass", "Dirt", "Sand", "Water", "Shallow Water", "Deep Water", "River", "Lake", "Pond", "Rocky", "Hill", "Mountain", "Forest", "Swamp", "Marsh", "Road", "Path"]
const NATURE_ITEMS := ["Tree (Small)", "Tree (Medium)", "Tree (Large)", "Palm Tree", "Pine Tree", "Coconut", "Bamboo", "Dead Tree", "Bush", "Flower", "Flower Tree", "Stone", "Small Rock", "Large Rock", "Rock Hill", "Green Hill"]
const OBJECT_ITEMS := ["Town Center", "House", "Barracks", "Archery Range", "Stable", "Siege Workshop", "Monastery", "Market", "Blacksmith", "Castle", "Keep", "Watch Tower", "Stone Wall", "Gate", "Fortress", "Temple", "Pagoda", "Stupa", "Wonder", "Ruins", "Rice Paddy", "Stilt House"]
const SPAWN_COLORS := ["#d94a36", "#347bd5", "#4ca65a", "#e4c044", "#9a62c9", "#e18c35", "#42b9b0", "#d56d9a"]

var canvas: Control
var map_data: Dictionary = {}
var map_name := "Untitled Kingdom"
var map_path := ""
var info: Label
var save_state: Label
var drawer: PanelContainer
var drawer_content: GridContainer
var drawer_scroll: ScrollContainer
var drawer_toggle_button: Button
var drawer_title: Label
var spawn_status: Label
var palette_tabs: HBoxContainer
var active_palette := "Terrain"
var brush_picker: OptionButton
var undo_stack: Array[Dictionary] = []
var redo_stack: Array[Dictionary] = []
var max_history := 30
var auto_save_timer: Timer
var dirty := false
var drawer_open := true
var selected_palette_item := "Grass"
var dialog: FileDialog
var export_dialog: FileDialog

func _ready() -> void:
    var royal_theme := Theme.new()
    royal_theme.default_font = load("res://assets/fonts/NotoSansMyanmar-Regular.ttf")
    theme = royal_theme
    _load_map()
    _build_ui()
    canvas.set_map(map_data)
    _show_palette("Terrain")
    _toggle_drawer()
    auto_save_timer = Timer.new()
    auto_save_timer.wait_time = AUTO_SAVE_SECONDS
    auto_save_timer.one_shot = false
    auto_save_timer.timeout.connect(_auto_save)
    add_child(auto_save_timer)
    auto_save_timer.start()
    if map_path.is_empty():
        _ensure_map_path()
    _set_save_state("Saved")
    call_deferred("_fit_canvas")


func _back_to_manager() -> void:
    _save_map()
    get_tree().change_scene_to_file("res://scenes/map_manager.tscn")

func _toggle_grid() -> void:
    canvas.show_grid = not canvas.show_grid
    canvas.queue_redraw()

func _toggle_collision() -> void:
    canvas.show_collision_preview = not canvas.show_collision_preview
    canvas.queue_redraw()

func _load_map() -> void:
    map_path = MapSession.selected_path
    if not map_path.is_empty() and FileAccess.file_exists(map_path):
        var file := FileAccess.open(map_path, FileAccess.READ)
        if file:
            var parsed = JSON.parse_string(file.get_as_text())
            if typeof(parsed) == TYPE_DICTIONARY and parsed.get("format", "") == "burma_map_v1":
                map_data = parsed
                map_name = str(map_data.get("name", "Untitled Kingdom"))
                _normalize_map()
                return
    map_name = "Untitled Kingdom"
    map_data = _blank_map(map_name, 82, 8)

func _blank_map(title: String, map_size: int, slots: int) -> Dictionary:
    return {"format":"burma_map_v1", "name":title, "width":map_size, "height":map_size, "tile_size":16, "spawn_slots":slots, "classification":"unofficial", "hardcore":false, "terrain":{}, "objects":[], "spawns":[], "layers":{"Base Terrain":true,"Nature":true,"Structures":true,"Units / Markers":true,"Player Spawns":true}, "metadata":{"author":"Player","description":"Created with Burma: Last Kings Map Editor"}}

func _normalize_map() -> void:
    var map_size := int(map_data.get("width", 82))
    if map_size not in [82, 126, 192]:
        map_size = 82
    map_data["width"] = map_size
    map_data["height"] = map_size
    map_data["tile_size"] = int(map_data.get("tile_size", 16))
    map_data["terrain"] = map_data.get("terrain", {})
    map_data["objects"] = map_data.get("objects", [])
    map_data["spawns"] = map_data.get("spawns", [])
    map_data["classification"] = "unofficial"
    map_data["hardcore"] = false
    var spawns: Array = map_data["spawns"]
    if spawns.size() > 8: spawns.resize(8)
    map_data["spawns"] = spawns

func _fit_canvas() -> void:
    if is_instance_valid(canvas):
        canvas.fit_to_view()

func _build_ui() -> void:
    var bg := ColorRect.new()
    bg.color = Color("#17100b")
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(bg)
    var root := VBoxContainer.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.add_theme_constant_override("separation", 5)
    root.add_theme_constant_override("margin_left", 8)
    root.add_theme_constant_override("margin_right", 8)
    root.add_theme_constant_override("margin_top", 6)
    root.add_theme_constant_override("margin_bottom", 6)
    add_child(root)

    var header := HBoxContainer.new()
    header.custom_minimum_size.y = 42
    header.add_theme_constant_override("separation", 5)
    root.add_child(header)
    _button(header, "‹ MAP HALL", _back_to_manager, 94)
    var title := Label.new()
    title.text = "♛  " + map_name
    title.add_theme_font_size_override("font_size", 17)
    title.add_theme_color_override("font_color", GOLD)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    header.add_child(title)
    var size_label := Label.new()
    size_label.text = "%d × %d  |  UNOFFICIAL" % [int(map_data.get("width",82)), int(map_data.get("height",82))]
    size_label.add_theme_color_override("font_color", CREAM)
    size_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    header.add_child(size_label)
    _button(header, "↶", _undo, 42)
    _button(header, "↷", _redo, 42)
    _button(header, "SAVE", _save_map, 58)
    save_state = Label.new()
    save_state.text = "Saved"
    save_state.add_theme_color_override("font_color", Color("#9fc58c"))
    save_state.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    header.add_child(save_state)

    var quick_tools := HBoxContainer.new()
    quick_tools.custom_minimum_size.y = 38
    quick_tools.add_theme_constant_override("separation", 4)
    root.add_child(quick_tools)
    _tool_button(quick_tools, "✋ Hand", "Hand")
    _tool_button(quick_tools, "⌖ Select / Move", "Select")
    _tool_button(quick_tools, "⟳ Rotate", "Rotate")
    _tool_button(quick_tools, "＋ Duplicate", "Duplicate")
    _tool_button(quick_tools, "⌫ Delete", "Erase")
    _button(quick_tools, "▦ Grid", _toggle_grid, 68)
    _button(quick_tools, "Collision", _toggle_collision, 82)
    _button(quick_tools, "−", func(): canvas.zoom_by(1.0 / 1.2), 38)
    _button(quick_tools, "+", func(): canvas.zoom_by(1.2), 38)

    canvas = Control.new()
    canvas.name = "MapWorkspace"
    canvas.set_script(load("res://scripts/map_canvas.gd"))
    canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
    canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    root.add_child(canvas)
    canvas.edit_started.connect(_push_undo_snapshot)
    canvas.changed.connect(_on_map_changed)
    canvas.cursor_info.connect(func(text: String): info.text = text)

    info = Label.new()
    info.text = "Choose an image below, then tap or drag on the map."
    info.custom_minimum_size.y = 20
    info.add_theme_font_size_override("font_size", 10)
    info.add_theme_color_override("font_color", GOLD)
    root.add_child(info)

    drawer = _panel()
    drawer.custom_minimum_size.y = 142
    drawer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    root.add_child(drawer)
    var drawer_v := VBoxContainer.new()
    drawer_v.add_theme_constant_override("separation", 5)
    drawer.add_child(drawer_v)
    var drawer_head := HBoxContainer.new()
    drawer_v.add_child(drawer_head)
    drawer_title = Label.new()
    drawer_title.text = "TERRAIN PALETTE  •  မြေပြင်အမျိုးအစား"
    drawer_title.add_theme_color_override("font_color", GOLD)
    drawer_title.add_theme_font_size_override("font_size", 12)
    drawer_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    drawer_head.add_child(drawer_title)
    _button(drawer_head, "BRUSH 1", _cycle_brush, 72)
    drawer_toggle_button = _button(drawer_head, "⌃ HIDE", _toggle_drawer, 68)
    palette_tabs = HBoxContainer.new()
    palette_tabs.add_theme_constant_override("separation", 4)
    drawer_v.add_child(palette_tabs)
    _tab_button("Terrain", "⛰")
    _tab_button("Nature", "♣")
    _tab_button("Objects", "⌂")
    _tab_button("Spawn", "⚑")
    _tab_button("Layers", "▤")
    drawer_scroll = ScrollContainer.new()
    drawer_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    drawer_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    drawer_v.add_child(drawer_scroll)
    drawer_content = GridContainer.new()
    drawer_content.columns = 8
    drawer_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    drawer_content.add_theme_constant_override("h_separation", 5)
    drawer_content.add_theme_constant_override("v_separation", 4)
    drawer_scroll.add_child(drawer_content)

    var footer := HBoxContainer.new()
    footer.custom_minimum_size.y = 42
    root.add_child(footer)
    _button(footer, "IMPORT", func(): dialog.popup_centered_ratio(0.75), 82)
    _button(footer, "EXPORT", func(): export_dialog.popup_centered_ratio(0.75), 82)
    _button(footer, "VALIDATE PATHS", _validate_paths, 118)
    var footer_spacer := Control.new()
    footer_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    footer.add_child(footer_spacer)
    spawn_status = Label.new()
    spawn_status.text = "SPAWNS: %d / %d" % [map_data.get("spawns", []).size(), int(map_data.get("spawn_slots", 8))]
    spawn_status.add_theme_color_override("font_color", CREAM)
    spawn_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    footer.add_child(spawn_status)

    dialog = FileDialog.new()
    dialog.access = FileDialog.ACCESS_FILESYSTEM
    dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
    dialog.add_filter("*.json ; Burma Map JSON")
    dialog.file_selected.connect(_import_selected)
    add_child(dialog)
    export_dialog = FileDialog.new()
    export_dialog.access = FileDialog.ACCESS_FILESYSTEM
    export_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
    export_dialog.add_filter("*.json ; Burma Map JSON")
    export_dialog.current_file = "burma_map.json"
    export_dialog.file_selected.connect(_export_selected)
    add_child(export_dialog)

func _panel() -> PanelContainer:
    var panel := PanelContainer.new()
    var style := StyleBoxFlat.new()
    style.bg_color = PANEL
    style.border_color = Color("#9b6b32")
    style.set_border_width_all(2)
    style.set_corner_radius_all(7)
    style.content_margin_left = 7
    style.content_margin_right = 7
    style.content_margin_top = 5
    style.content_margin_bottom = 5
    panel.add_theme_stylebox_override("panel", style)
    return panel

func _button(parent: Node, text_value: String, callback: Callable, min_width: float = 0) -> Button:
    var b := Button.new()
    b.text = text_value
    b.custom_minimum_size = Vector2(min_width, 34)
    b.add_theme_font_size_override("font_size", 11)
    _style_button(b)
    b.pressed.connect(callback)
    parent.add_child(b)
    return b


func _style_button(button: Button) -> void:
    var normal := StyleBoxFlat.new()
    normal.bg_color = Color("#54351f")
    normal.border_color = Color("#b68a45")
    normal.set_border_width_all(1)
    normal.set_corner_radius_all(5)
    normal.content_margin_left = 5
    normal.content_margin_right = 5
    var hover := normal.duplicate() as StyleBoxFlat
    hover.bg_color = Color("#704a29")
    hover.border_color = Color("#e3bd6b")
    var pressed := normal.duplicate() as StyleBoxFlat
    pressed.bg_color = Color("#2b1a10")
    pressed.border_color = Color("#f0cf80")
    button.add_theme_stylebox_override("normal", normal)
    button.add_theme_stylebox_override("hover", hover)
    button.add_theme_stylebox_override("pressed", pressed)
    button.add_theme_color_override("font_color", CREAM)
    button.add_theme_color_override("font_hover_color", Color("#fff0c8"))
    button.add_theme_color_override("font_pressed_color", GOLD)

func _tool_button(parent: Node, label: String, tool_name: String) -> void:
    var b := _button(parent, label, func():
        canvas.active_tool = tool_name
        info.text = "Tool selected: " + tool_name
        if tool_name in ["Rotate", "Duplicate", "Erase"]:
            info.text += " — tap an object on the map."
    )
    b.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _tab_button(tab_name: String, glyph: String) -> void:
    var b := Button.new()
    b.text = glyph + "  " + tab_name
    b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    b.custom_minimum_size.y = 34
    b.add_theme_font_size_override("font_size", 11)
    _style_button(b)
    b.pressed.connect(func(): _show_palette(tab_name))
    palette_tabs.add_child(b)

func _show_palette(tab_name: String) -> void:
    active_palette = tab_name
    for child in drawer_content.get_children(): child.queue_free()
    match tab_name:
        "Terrain":
            drawer_title.text = "TERRAIN PALETTE  •  မြေပြင်"
            for item in TERRAIN_ITEMS: _add_asset_card(item, "terrain")
            _add_brush_controls()
        "Nature":
            drawer_title.text = "NATURE PALETTE  •  သဘာဝပတ်ဝန်းကျင်"
            for item in NATURE_ITEMS: _add_asset_card(item, "object")
        "Objects":
            drawer_title.text = "OBJECTS PALETTE  •  အဆောက်အအုံနှင့် အလှဆင်"
            for item in OBJECT_ITEMS: _add_asset_card(item, "object")
        "Spawn":
            drawer_title.text = "PLAYER SPAWNS  •  ကစားသမားနေရာ"
            for i in range(8): _add_spawn_card(i)
        "Layers":
            drawer_title.text = "LAYERS  •  အလွှာများ"
            _add_layer_controls()
    drawer_open = true
    drawer.visible = true
    drawer_scroll.visible = true
    drawer.custom_minimum_size.y = 142
    if is_instance_valid(drawer_toggle_button): drawer_toggle_button.text = "⌃ HIDE"

func _add_asset_card(item_name: String, kind: String) -> void:
    var card := Button.new()
    card.custom_minimum_size = Vector2(76, 58)
    card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    card.add_theme_font_size_override("font_size", 9)
    _style_button(card)
    card.clip_text = true
    var path := ""
    if kind == "terrain":
        path = "res://assets/palette/" + item_name.to_lower().replace(" ", "_") + ".png"
    else:
        path = _object_icon_path(item_name)
    if not path.is_empty() and ResourceLoader.exists(path):
        card.icon = load(path)
        card.expand_icon = true
        card.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
        card.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
    card.text = item_name
    card.pressed.connect(func():
        selected_palette_item = item_name
        if kind == "terrain":
            canvas.active_terrain = item_name
            canvas.active_tool = "Terrain"
        else:
            canvas.active_object = item_name
            canvas.active_tool = "Object"
        info.text = "Selected: " + item_name + " — tap or drag on the map."
    )
    drawer_content.add_child(card)

func _add_spawn_card(index: int) -> void:
    var card := Button.new()
    card.custom_minimum_size = Vector2(82, 52)
    card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    card.text = "●  PLAYER %d" % (index + 1)
    card.add_theme_color_override("font_color", Color(SPAWN_COLORS[index]))
    card.disabled = index >= int(map_data.get("spawn_slots", 8))
    card.pressed.connect(func():
        canvas.active_spawn_index = index
        canvas.active_tool = "Spawn"
        info.text = "Player %d selected — tap the map to place or move this spawn." % (index + 1)
    )
    drawer_content.add_child(card)

func _add_brush_controls() -> void:
    var label := Label.new()
    label.text = "Brush Size"
    label.add_theme_color_override("font_color", CREAM)
    drawer_content.add_child(label)
    brush_picker = OptionButton.new()
    for value in [1, 2, 4, 8, 16]: brush_picker.add_item("%d" % value, value)
    brush_picker.select(0)
    brush_picker.item_selected.connect(func(index: int): canvas.brush_radius = brush_picker.get_item_id(index))
    drawer_content.add_child(brush_picker)
    var smart := CheckButton.new()
    smart.text = "Smart Brush"
    smart.button_pressed = true
    drawer_content.add_child(smart)
    var individual := CheckButton.new()
    individual.text = "Individual Tile"
    drawer_content.add_child(individual)
    smart.toggled.connect(func(enabled: bool):
        canvas.smart_brush = enabled
        if enabled: individual.button_pressed = false
    )
    individual.toggled.connect(func(enabled: bool):
        if enabled:
            smart.button_pressed = false
            canvas.smart_brush = false
            canvas.brush_radius = 1
            brush_picker.select(0)
        else:
            canvas.smart_brush = true
    )

func _add_layer_controls() -> void:
    var layers: Array[String] = ["Base Terrain", "Nature", "Structures", "Units / Markers", "Player Spawns"]
    for layer_name in layers:
        var check := CheckButton.new()
        check.text = layer_name
        check.button_pressed = bool(map_data.get("layers", {}).get(layer_name, true))
        check.toggled.connect(_on_layer_toggled.bind(layer_name))
        drawer_content.add_child(check)

func _on_layer_toggled(enabled: bool, layer_name: String) -> void:
    if not map_data.has("layers"): map_data["layers"] = {}
    map_data["layers"][layer_name] = enabled
    canvas.set_layer_visibility(layer_name, enabled)
    _mark_dirty()

func _object_icon_path(object_name: String) -> String:
    var key := object_name.to_lower().replace(" ", "_").replace("(", "").replace(")", "")
    var path := "res://assets/objects/" + key + ".png"
    if ResourceLoader.exists(path): return path
    if object_name == "Small Rock": return "res://assets/objects/stone.png"
    if object_name == "Large Rock": return "res://assets/objects/rock_hill.png"
    return ""

func _cycle_brush() -> void:
    if brush_picker == null: return
    var next := (brush_picker.selected + 1) % brush_picker.item_count
    brush_picker.select(next)
    canvas.brush_radius = brush_picker.get_item_id(next)

func _toggle_drawer() -> void:
    drawer_open = not drawer_open
    drawer_scroll.visible = drawer_open
    drawer.custom_minimum_size.y = 142 if drawer_open else 78
    drawer_toggle_button.text = "⌃ HIDE" if drawer_open else "⌄ SHOW"

func _push_undo_snapshot() -> void:
    undo_stack.append(map_data.duplicate(true))
    if undo_stack.size() > max_history: undo_stack.pop_front()
    redo_stack.clear()

func _undo() -> void:
    if undo_stack.is_empty(): info.text = "Nothing to undo."; return
    redo_stack.append(map_data.duplicate(true))
    map_data = undo_stack.pop_back()
    canvas.set_map(map_data)
    _mark_dirty()
    info.text = "Undo complete."

func _redo() -> void:
    if redo_stack.is_empty(): info.text = "Nothing to redo."; return
    undo_stack.append(map_data.duplicate(true))
    map_data = redo_stack.pop_back()
    canvas.set_map(map_data)
    _mark_dirty()
    info.text = "Redo complete."

func _on_map_changed() -> void:
    _mark_dirty()

func _mark_dirty() -> void:
    dirty = true
    _set_save_state("Unsaved changes")
    if is_instance_valid(spawn_status): spawn_status.text = "SPAWNS: %d / %d" % [map_data.get("spawns", []).size(), int(map_data.get("spawn_slots", 8))]

func _auto_save() -> void:
    if dirty: _save_map()

func _set_save_state(value: String) -> void:
    if is_instance_valid(save_state):
        save_state.text = value
        save_state.add_theme_color_override("font_color", Color("#e6c36d") if value != "Saved" else Color("#9fc58c"))

func _ensure_map_path() -> void:
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MAP_DIR))
    var safe := map_name.validate_filename()
    if safe.is_empty(): safe = "Untitled Kingdom"
    map_path = MAP_DIR + "/" + safe + ".json"
    var suffix := 2
    while FileAccess.file_exists(map_path):
        map_path = MAP_DIR + "/" + safe + " %d.json" % suffix
        suffix += 1

func _save_map() -> void:
    _prepare_map_data()
    if map_path.is_empty(): _ensure_map_path()
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MAP_DIR))
    var file := FileAccess.open(map_path, FileAccess.WRITE)
    if file == null:
        _set_save_state("Save failed")
        info.text = "Save failed. Check device storage permissions."
        return
    file.store_string(JSON.stringify(map_data, "\t"))
    dirty = false
    MapSession.selected_path = map_path
    _set_save_state("Saved")
    info.text = "Auto-saved / Saved: " + map_name

func _prepare_map_data() -> void:
    map_data["format"] = "burma_map_v1"
    map_data["name"] = map_name
    map_data["width"] = int(map_data.get("width", 82))
    map_data["height"] = int(map_data.get("height", 82))
    map_data["tile_size"] = int(map_data.get("tile_size", 16))
    map_data["classification"] = "unofficial"
    map_data["hardcore"] = false
    map_data["metadata"] = {"author":"Player", "description":"Created with Burma: Last Kings Map Editor"}

func _export_selected(path: String) -> void:
    _prepare_map_data()
    var output_path := path if path.to_lower().ends_with(".json") else path + ".json"
    var file := FileAccess.open(output_path, FileAccess.WRITE)
    if file:
        file.store_string(JSON.stringify(map_data, "\t"))
        info.text = "Exported UNOFFICIAL map: " + output_path
    else:
        info.text = "Export failed."

func _import_selected(path: String) -> void:
    var file := FileAccess.open(path, FileAccess.READ)
    if file == null: info.text = "Cannot open selected file."; return
    var parsed = JSON.parse_string(file.get_as_text())
    if typeof(parsed) != TYPE_DICTIONARY or parsed.get("format", "") != "burma_map_v1":
        info.text = "Invalid Burma Map JSON."; return
    var map_size := int(parsed.get("width", 0))
    if map_size not in [82, 126, 192] or int(parsed.get("height", 0)) != map_size:
        info.text = "Import rejected: supported sizes are 82, 126 or 192."; return
    map_data = parsed
    map_name = str(map_data.get("name", "Imported Map"))
    _normalize_map()
    canvas.set_map(map_data)
    map_path = ""
    _ensure_map_path()
    _mark_dirty()
    info.text = "Imported as UNOFFICIAL map."

func _validate_paths() -> void:
    var warnings: Array[String] = []
    var size := int(map_data.get("width", 82))
    var spawns: Array = map_data.get("spawns", [])
    if spawns.size() < 2:
        warnings.append("At least two Player Spawns are recommended.")
    var blocked: Dictionary = {}
    for obj in map_data.get("objects", []):
        if _is_blocking_type(str(obj.get("type", ""))):
            blocked[Vector2i(int(obj.get("x", -1)), int(obj.get("y", -1)))] = true
    for spawn in spawns:
        var x := int(spawn.get("x", -1))
        var y := int(spawn.get("y", -1))
        if x < 0 or y < 0 or x >= size or y >= size:
            warnings.append("A spawn is outside the map bounds.")
        elif blocked.has(Vector2i(x, y)):
            warnings.append("A spawn overlaps a blocking object.")
    if spawns.size() >= 2:
        var first := Vector2i(int(spawns[0].get("x", 0)), int(spawns[0].get("y", 0)))
        var reachable := _flood_reachable(first, size, blocked)
        for i in range(1, spawns.size()):
            var target := Vector2i(int(spawns[i].get("x", 0)), int(spawns[i].get("y", 0)))
            if not reachable.has(target):
                warnings.append("Player %d and Player %d may be disconnected by blocking objects." % [int(spawns[0].get("id", 1)), int(spawns[i].get("id", i + 1))])
    var objects: Array = map_data.get("objects", [])
    if objects.size() > 1800:
        warnings.append("High object count may affect mobile performance.")
    if warnings.is_empty():
        info.text = "Path Validation: no basic warnings found. Save remains available."
    else:
        info.text = "Path Validation Warning: " + " | ".join(warnings) + "  •  Saving is still allowed."

func _is_blocking_type(type_name: String) -> bool:
    var s := type_name.to_lower()
    if "flower" in s or "bush" in s or s == "stone" or "small rock" in s or "green hill" in s:
        return false
    if "tree" in s or "palm" in s or "pine" in s or "coconut" in s or "bamboo" in s:
        return true
    if "rock hill" in s or "mountain" in s or "large rock" in s:
        return true
    return true

func _flood_reachable(start: Vector2i, map_size: int, blocked: Dictionary) -> Dictionary:
    var visited: Dictionary = {}
    if start.x < 0 or start.y < 0 or start.x >= map_size or start.y >= map_size or blocked.has(start):
        return visited
    var queue: Array[Vector2i] = [start]
    visited[start] = true
    var head := 0
    var directions := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
    while head < queue.size():
        var current := queue[head]
        head += 1
        for direction in directions:
            var next: Vector2i = current + direction
            if next.x < 0 or next.y < 0 or next.x >= map_size or next.y >= map_size:
                continue
            if visited.has(next) or blocked.has(next):
                continue
            visited[next] = true
            queue.append(next)
    return visited

