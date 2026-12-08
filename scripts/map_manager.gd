extends Control

const MAP_DIR := "user://maps"
const GOLD := Color("#d9ad55")
const CREAM := Color("#ead9b5")
const PANEL := Color("#28180f")
const OFFICIAL_MAPS := [{"name":"River Crown Valley", "size":126, "players":8, "preview":"res://assets/official_frontier_map.png", "description":"Official 8-player skirmish test map • Read-only source"}]

var selected_path := ""
var selected_name := ""
var grid: GridContainer
var detail_preview: TextureRect
var detail_title: Label
var detail_meta: Label
var status: Label
var action_bar: HBoxContainer
var new_dialog: AcceptDialog
var name_input: LineEdit
var size_picker: OptionButton
var spawn_picker: OptionButton
var import_dialog: FileDialog
var selected_card: PanelContainer
var selected_is_official := false
var selected_data: Dictionary = {}

func _ready() -> void:
    var royal_theme := Theme.new()
    royal_theme.default_font = load("res://assets/fonts/NotoSansMyanmar-Regular.ttf")
    theme = royal_theme
    selected_path = MapSession.selected_path
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MAP_DIR))
    _build_ui()
    _refresh_maps()

func _build_ui() -> void:
    var bg := ColorRect.new()
    bg.color = Color("#130d09")
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(bg)

    var root := VBoxContainer.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.add_theme_constant_override("separation", 8)
    root.add_theme_constant_override("margin_left", 18)
    root.add_theme_constant_override("margin_right", 18)
    root.add_theme_constant_override("margin_top", 12)
    root.add_theme_constant_override("margin_bottom", 10)
    add_child(root)

    var header := HBoxContainer.new()
    header.custom_minimum_size.y = 52
    root.add_child(header)
    var title := Label.new()
    title.text = "♛  ROYAL MAP CHAMBER  |  မြေပုံမှတ်တမ်းခန်း"
    title.add_theme_font_size_override("font_size", 23)
    title.add_theme_color_override("font_color", GOLD)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    header.add_child(title)
    _button(header, "BACK  ‹", func(): get_tree().change_scene_to_file("res://scenes/main.tscn"), 110)

    var library_panel := _panel()
    library_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
    root.add_child(library_panel)
    var library := VBoxContainer.new()
    library.add_theme_constant_override("separation", 8)
    library_panel.add_child(library)
    var library_head := HBoxContainer.new()
    library.add_child(library_head)
    var library_label := Label.new()
    library_label.text = "MAP LIBRARY  •  မြေပုံစာရင်း"
    library_label.add_theme_color_override("font_color", GOLD)
    library_label.add_theme_font_size_override("font_size", 15)
    library_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    library_head.add_child(library_label)
    _button(library_head, "＋ NEW MAP", _show_new_dialog, 112)
    _button(library_head, "IMPORT", func(): import_dialog.popup_centered_ratio(0.75), 82)

    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    library.add_child(scroll)
    grid = GridContainer.new()
    grid.columns = 3
    grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    grid.add_theme_constant_override("h_separation", 10)
    grid.add_theme_constant_override("v_separation", 8)
    scroll.add_child(grid)

    var detail_panel := _panel()
    detail_panel.custom_minimum_size.y = 92
    root.add_child(detail_panel)
    var detail_row := HBoxContainer.new()
    detail_row.add_theme_constant_override("separation", 9)
    detail_panel.add_child(detail_row)
    detail_preview = TextureRect.new()
    detail_preview.custom_minimum_size = Vector2(105, 70)
    detail_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    detail_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    detail_row.add_child(detail_preview)
    var detail_text := VBoxContainer.new()
    detail_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    detail_text.add_theme_constant_override("separation", 3)
    detail_row.add_child(detail_text)
    detail_title = Label.new()
    detail_title.text = "No map selected"
    detail_title.add_theme_font_size_override("font_size", 17)
    detail_title.add_theme_color_override("font_color", CREAM)
    detail_text.add_child(detail_title)
    detail_meta = Label.new()
    detail_meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    detail_meta.add_theme_font_size_override("font_size", 10)
    detail_meta.add_theme_color_override("font_color", Color("#c7b28d"))
    detail_text.add_child(detail_meta)
    action_bar = HBoxContainer.new()
    action_bar.add_theme_constant_override("separation", 4)
    detail_row.add_child(action_bar)
    _button(action_bar, "OPEN", _open_selected, 72)
    _button(action_bar, "PREVIEW", _preview_selected, 82)
    _button(action_bar, "RENAME", _rename_selected, 78)
    _button(action_bar, "COPY", _duplicate_selected, 70)
    _button(action_bar, "DELETE", _delete_selected, 72)

    status = Label.new()
    status.text = "Custom maps are saved locally and classified as UNOFFICIAL."
    status.add_theme_color_override("font_color", Color("#d9bd83"))
    status.add_theme_font_size_override("font_size", 11)
    root.add_child(status)

    new_dialog = AcceptDialog.new()
    new_dialog.title = "CREATE NEW MAP  •  မြေပုံအသစ်"
    new_dialog.dialog_text = "Enter map details"
    var form := VBoxContainer.new()
    form.custom_minimum_size.x = 330
    new_dialog.add_child(form)
    var name_label := Label.new()
    name_label.text = "Map Name / မြေပုံအမည်"
    form.add_child(name_label)
    name_input = LineEdit.new()
    name_input.text = "Untitled Kingdom"
    form.add_child(name_input)
    var size_label := Label.new()
    size_label.text = "Map Size"
    form.add_child(size_label)
    size_picker = OptionButton.new()
    size_picker.add_item("82 × 82  •  Default", 82)
    size_picker.add_item("126 × 126", 126)
    size_picker.add_item("192 × 192", 192)
    form.add_child(size_picker)
    var spawn_label := Label.new()
    spawn_label.text = "Spawn Slots"
    form.add_child(spawn_label)
    spawn_picker = OptionButton.new()
    for count in range(2, 9):
        spawn_picker.add_item("%d Players" % count, count)
    spawn_picker.select(6)
    form.add_child(spawn_picker)
    new_dialog.confirmed.connect(_create_map)
    add_child(new_dialog)

    import_dialog = FileDialog.new()
    import_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
    import_dialog.access = FileDialog.ACCESS_FILESYSTEM
    import_dialog.add_filter("*.json ; Burma Map JSON")
    import_dialog.file_selected.connect(_import_map)
    add_child(import_dialog)

func _panel() -> PanelContainer:
    var p := PanelContainer.new()
    var style := StyleBoxFlat.new()
    style.bg_color = PANEL
    style.border_color = Color("#9b6b32")
    style.set_border_width_all(2)
    style.set_corner_radius_all(8)
    style.content_margin_left = 10
    style.content_margin_right = 10
    style.content_margin_top = 10
    style.content_margin_bottom = 10
    p.add_theme_stylebox_override("panel", style)
    return p

func _button(parent: Node, text_value: String, callback: Callable, min_width: float = 0) -> Button:
    var b := Button.new()
    b.text = text_value
    b.custom_minimum_size = Vector2(min_width, 42)
    b.add_theme_font_size_override("font_size", 12)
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
    normal.content_margin_left = 6
    normal.content_margin_right = 6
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

func _refresh_maps() -> void:
    for child in grid.get_children():
        child.queue_free()
    for official in OFFICIAL_MAPS:
        _add_map_card(str(official.name), int(official.size), int(official.players), true, "", load(str(official.preview)))
    var files := DirAccess.get_files_at(MAP_DIR)
    for file_name in files:
        if file_name.get_extension().to_lower() != "json":
            continue
        var path := MAP_DIR + "/" + file_name
        var data := _read_map(path)
        if data.is_empty():
            continue
        var map_size := int(data.get("width", 82))
        var players := int(data.get("spawns", []).size())
        _add_map_card(str(data.get("name", file_name.get_basename())), map_size, players, false, path, _make_preview(data))
    if selected_path != "" and FileAccess.file_exists(selected_path):
        var selected := _read_map(selected_path)
        if not selected.is_empty():
            _select_map(str(selected.get("name", "Untitled Map")), int(selected.get("width",82)), selected.get("spawns",[]).size(), false, selected_path, _make_preview(selected))
    if selected_path != "" and not FileAccess.file_exists(selected_path):
        selected_path = ""
        selected_name = ""
        selected_data.clear()
        _show_empty_detail()
    elif selected_path == "" and not selected_is_official:
        _show_empty_detail()

func _add_map_card(map_title: String, map_size: int, players: int, is_official: bool, path: String, preview: Texture2D) -> void:
    var card := PanelContainer.new()
    card.custom_minimum_size = Vector2(190, 185)
    var style := StyleBoxFlat.new()
    style.bg_color = Color("#342014")
    style.border_color = GOLD if path == selected_path and not is_official else Color("#76502a")
    style.set_border_width_all(2)
    style.set_corner_radius_all(7)
    style.content_margin_left = 7
    style.content_margin_right = 7
    style.content_margin_top = 7
    style.content_margin_bottom = 7
    card.add_theme_stylebox_override("panel", style)
    grid.add_child(card)
    var content := VBoxContainer.new()
    content.add_theme_constant_override("separation", 4)
    card.add_child(content)
    var thumb := TextureRect.new()
    thumb.custom_minimum_size = Vector2(0, 105)
    thumb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    thumb.texture = preview
    content.add_child(thumb)
    var title := Label.new()
    title.text = map_title
    title.clip_text = true
    title.add_theme_color_override("font_color", GOLD)
    title.add_theme_font_size_override("font_size", 13)
    content.add_child(title)
    var meta := Label.new()
    meta.text = "%d × %d  •  %d Spawn  •  %s" % [map_size, map_size, players, "OFFICIAL" if is_official else "UNOFFICIAL"]
    meta.add_theme_font_size_override("font_size", 10)
    meta.add_theme_color_override("font_color", CREAM)
    content.add_child(meta)
    var hit := Button.new()
    hit.text = "SELECT"
    hit.custom_minimum_size.y = 32
    hit.add_theme_font_size_override("font_size", 10)
    _style_button(hit)
    hit.pressed.connect(func(): _select_map(map_title, map_size, players, is_official, path, preview))
    content.add_child(hit)

func _select_map(map_title: String, map_size: int, players: int, is_official: bool, path: String, preview: Texture2D) -> void:
    selected_name = map_title
    selected_path = path
    selected_is_official = is_official
    MapSession.selected_path = path
    selected_data = _read_map(path) if path != "" else {}
    detail_preview.texture = preview
    detail_title.text = map_title
    detail_meta.text = "%d × %d tiles\n%d / 8 Player Spawns\n%s\n%s" % [map_size, map_size, players, "OFFICIAL • READ ONLY" if is_official else "UNOFFICIAL • EDITABLE", "Hardcore source map" if is_official else "Local custom map"]
    for child in action_bar.get_children():
        child.queue_free()
    if is_official:
        _button(action_bar, "PREVIEW", _preview_selected, 82)
        _button(action_bar, "CREATE COPY", func(): _create_official_copy(map_size), 105)
    else:
        _button(action_bar, "OPEN", _open_selected, 72)
        _button(action_bar, "PREVIEW", _preview_selected, 82)
        _button(action_bar, "RENAME", _rename_selected, 78)
        _button(action_bar, "COPY", _duplicate_selected, 70)
        _button(action_bar, "DELETE", _delete_selected, 72)

func _show_empty_detail() -> void:
    detail_preview.texture = null
    detail_title.text = "No map selected"
    detail_meta.text = "Choose a map card or create a new kingdom map."
    for child in action_bar.get_children():
        child.queue_free()
    var open_button := _button(action_bar, "OPEN", _open_selected, 72)
    var preview_button := _button(action_bar, "PREVIEW", _preview_selected, 82)
    var rename_button := _button(action_bar, "RENAME", _rename_selected, 78)
    var copy_button := _button(action_bar, "COPY", _duplicate_selected, 70)
    var delete_button := _button(action_bar, "DELETE", _delete_selected, 72)
    open_button.disabled = true
    preview_button.disabled = true
    rename_button.disabled = true
    copy_button.disabled = true
    delete_button.disabled = true

func _preview_selected() -> void:
    if selected_name.is_empty(): return
    status.text = "Preview selected: %s  •  %s" % [selected_name, "Official source is read-only" if selected_is_official else "UNOFFICIAL map preview"]

func _show_new_dialog() -> void:
    name_input.text = "Untitled Kingdom"
    size_picker.select(0)
    spawn_picker.select(6)
    new_dialog.popup_centered()

func _create_map() -> void:
    var map_size := size_picker.get_selected_id()
    var slots := spawn_picker.get_selected_id()
    var map_title := name_input.text.strip_edges()
    if map_title.is_empty():
        map_title = "Untitled Kingdom"
    var data := _blank_map(map_title, map_size, slots)
    var path := _unique_path(map_title)
    if _write_map(path, data):
        selected_path = path
        MapSession.selected_path = path
        get_tree().change_scene_to_file("res://scenes/map_editor.tscn")
    else:
        status.text = "Could not create map. Storage write failed."

func _create_official_copy(map_size: int) -> void:
    var title := "River Crown Valley Copy"
    var data: Dictionary = {}
    if FileAccess.file_exists("res://assets/official_frontier_map.json"):
        var source := FileAccess.open("res://assets/official_frontier_map.json", FileAccess.READ)
        if source:
            var parsed = JSON.parse_string(source.get_as_text())
            if typeof(parsed) == TYPE_DICTIONARY:
                data = parsed
    if data.is_empty():
        data = _blank_map(title, 192, 8)
    data["name"] = title
    data["classification"] = "unofficial"
    data["hardcore"] = false
    var path := _unique_path(title)
    if _write_map(path, data):
        selected_path = path
        MapSession.selected_path = path
        get_tree().change_scene_to_file("res://scenes/map_editor.tscn")

func _blank_map(map_title: String, map_size: int, spawn_slots: int) -> Dictionary:
    return {"format":"burma_map_v1", "name":map_title, "width":map_size, "height":map_size, "tile_size":16, "spawn_slots":spawn_slots, "classification":"unofficial", "hardcore":false, "terrain":{}, "objects":[], "spawns":[], "layers":{"Base Terrain":true,"Nature":true,"Structures":true,"Units / Markers":true,"Player Spawns":true}, "metadata":{"author":"Player","description":"Created with Burma: Last Kings Map Editor"}}

func _unique_path(title: String) -> String:
    var safe := title.validate_filename()
    if safe.is_empty(): safe = "Untitled Kingdom"
    var path := MAP_DIR + "/" + safe + ".json"
    var index := 2
    while FileAccess.file_exists(path):
        path = MAP_DIR + "/" + safe + " %d.json" % index
        index += 1
    return path

func _read_map(path: String) -> Dictionary:
    if path.is_empty(): return {}
    var file := FileAccess.open(path, FileAccess.READ)
    if file == null: return {}
    var parsed = JSON.parse_string(file.get_as_text())
    if typeof(parsed) != TYPE_DICTIONARY or str(parsed.get("format", "")) != "burma_map_v1": return {}
    return parsed

func _write_map(path: String, data: Dictionary) -> bool:
    var file := FileAccess.open(path, FileAccess.WRITE)
    if file == null: return false
    file.store_string(JSON.stringify(data, "\t"))
    return true

func _open_selected() -> void:
    if selected_is_official or selected_path.is_empty(): return
    MapSession.selected_path = selected_path
    get_tree().change_scene_to_file("res://scenes/map_editor.tscn")

func _rename_selected() -> void:
    if selected_is_official or selected_path.is_empty(): return
    var dialog := ConfirmationDialog.new()
    dialog.title = "RENAME MAP"
    var input := LineEdit.new()
    input.text = selected_name
    input.custom_minimum_size.x = 320
    dialog.add_child(input)
    dialog.confirmed.connect(func():
        var new_name := input.text.strip_edges().validate_filename()
        if new_name.is_empty(): return
        var new_path := MAP_DIR + "/" + new_name + ".json"
        if new_path == selected_path:
            return
        if FileAccess.file_exists(new_path):
            status.text = "A map with that name already exists."
            return
        var data := _read_map(selected_path)
        data["name"] = new_name
        if _write_map(new_path, data):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(selected_path))
            selected_path = new_path
            selected_name = new_name
            _refresh_maps()
            _select_map(new_name, int(data.get("width",82)), data.get("spawns",[]).size(), false, new_path, _make_preview(data))
    )
    add_child(dialog)
    dialog.popup_centered()

func _duplicate_selected() -> void:
    if selected_is_official or selected_path.is_empty(): return
    var data := _read_map(selected_path)
    if data.is_empty(): return
    var copy_name := selected_name + " Copy"
    data["name"] = copy_name
    var path := _unique_path(copy_name)
    if _write_map(path, data):
        _refresh_maps()
        _select_map(copy_name, int(data.get("width",82)), data.get("spawns",[]).size(), false, path, _make_preview(data))
        status.text = "Map duplicated: " + copy_name

func _delete_selected() -> void:
    if selected_is_official or selected_path.is_empty(): return
    var confirm := ConfirmationDialog.new()
    confirm.title = "DELETE MAP?"
    confirm.dialog_text = "Delete '%s'? This cannot be undone." % selected_name
    confirm.confirmed.connect(func():
        DirAccess.remove_absolute(ProjectSettings.globalize_path(selected_path))
        selected_path = ""
        selected_name = ""
        MapSession.selected_path = ""
        selected_data.clear()
        _refresh_maps()
        _show_empty_detail()
        status.text = "Map deleted."
    )
    add_child(confirm)
    confirm.popup_centered()

func _import_map(path: String) -> void:
    var data := _read_map(path)
    if data.is_empty():
        status.text = "Invalid map. Expected burma_map_v1 JSON."
        return
    var map_size := int(data.get("width", 0))
    if map_size not in [82, 126, 192] or int(data.get("height", 0)) != map_size:
        status.text = "Unsupported map dimensions."
        return
    data["classification"] = "unofficial"
    data["hardcore"] = false
    var map_title := str(data.get("name", "Imported Map"))
    var out_path := _unique_path(map_title)
    if _write_map(out_path, data):
        _refresh_maps()
        _select_map(map_title, map_size, data.get("spawns",[]).size(), false, out_path, _make_preview(data))
        status.text = "Imported as UNOFFICIAL: " + map_title

func _make_preview(data: Dictionary) -> Texture2D:
    var map_size := int(data.get("width", 82))
    var img := Image.create(map_size, map_size, false, Image.FORMAT_RGBA8)
    img.fill(Color("#a5a77c"))
    var terrain: Dictionary = data.get("terrain", {})
    for key in terrain:
        var xy := str(key).split(",")
        if xy.size() != 2: continue
        var x := int(xy[0]); var y := int(xy[1])
        if x >= 0 and y >= 0 and x < map_size and y < map_size:
            img.set_pixel(x, y, _terrain_color(str(terrain[key])))
    for obj in data.get("objects", []):
        var x := int(obj.get("x", -1)); var y := int(obj.get("y", -1))
        if x >= 0 and y >= 0 and x < map_size and y < map_size:
            img.set_pixel(x, y, Color("#355a2b"))
    for spawn in data.get("spawns", []):
        var x := int(spawn.get("x", -1)); var y := int(spawn.get("y", -1))
        if x >= 0 and y >= 0 and x < map_size and y < map_size:
            img.set_pixel(x, y, Color("#e3bb58"))
    return ImageTexture.create_from_image(img)

func _terrain_color(name: String) -> Color:
    match name:
        "Grass": return Color("#a5a77c")
        "Dirt": return Color("#947456")
        "Sand": return Color("#d7c18c")
        "Water", "River", "Deep Water", "Shallow Water", "Lake", "Pond": return Color("#5c91a0")
        "Rocky", "Rock": return Color("#858277")
        "Road", "Path": return Color("#b69a72")
        "Forest": return Color("#526c43")
        "Swamp", "Marsh": return Color("#74836b")
    return Color("#a5a77c")
