extends Control

class SpawnMarkerOverlay:
    extends Control
    var marker_points: Array[Vector2] = []
    var marker_colors: Array[Color] = []
    var marker_selected: Array[bool] = []

    func _draw() -> void:
        var font := get_theme_default_font()
        for i in range(marker_points.size()):
            var p := marker_points[i]
            var c: Color = marker_colors[i] if i < marker_colors.size() else Color("#d8ad55")
            var is_selected := marker_selected[i] if i < marker_selected.size() else false
            if is_selected:
                draw_circle(p, 21.0, Color(1.0, 0.82, 0.34, 0.20))
                draw_arc(p, 20.0, 0.0, TAU, 32, Color("#fff0b2"), 2.5)
            draw_circle(p, 16.0, Color("#160e08", 0.96))
            draw_circle(p, 13.0, c)
            draw_arc(p, 13.5, 0.0, TAU, 32, Color("#ffe5a0"), 2.0)
            var label := str(i + 1)
            var label_size := 15
            var text_width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size).x
            var text_pos := p + Vector2(-text_width * 0.5, 5.0)
            draw_string(font, text_pos + Vector2(1.0, 1.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, Color(0.05, 0.04, 0.03, 0.95))
            draw_string(font, text_pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, Color.WHITE)

const GOLD := Color("#e2b65e")
const CREAM := Color("#f0dfbd")
const PANEL := Color("#21140e")
const OFFICIAL := [{"name":"River Crown Valley", "width":126, "height":126, "preview":"res://assets/official_frontier_map.png", "data":"res://assets/official_frontier_map.json", "kind":"Official"}]
const FACTIONS := ["Myanmar", "Japan", "Rome", "Random"]
const COLORS := [Color("#d93636"), Color("#2875d5"), Color("#3b9b55"), Color("#e0bd35"), Color("#9b59b6"), Color("#27a7a7"), Color("#d47a35"), Color("#d7d7d7")]

var players: Array[Dictionary] = []
var selected_map: Dictionary = {}
var map_dialog: Window
var map_preview: TextureRect
var spawn_overlay: SpawnMarkerOverlay
var map_name_label: Label
var map_meta_label: Label
var gold_picker: OptionButton
var speed_picker: OptionButton
var ai_picker: OptionButton
var status_label: Label
var slot_rows: VBoxContainer
var selected_spawn_slot := 0
var map_click_target_picker: OptionButton

func _ready() -> void:
    theme = Theme.new()
    theme.default_font = load("res://assets/fonts/NotoSansMyanmar-Regular.ttf")
    _init_players()
    _select_default_map()
    _build_ui()

func _init_players() -> void:
    players.clear()
    for i in range(8):
        players.append({"type":"Human" if i == 0 else ("Computer" if i == 1 else "Open"), "faction":"Myanmar" if i == 0 else "Random", "team":1 if i == 0 else (2 if i == 1 else 0), "color":i, "spawn":i if i < 2 else -1})

func _select_default_map() -> void:
    var m: Dictionary = OFFICIAL[0].duplicate(true)
    var f := FileAccess.open(m.data, FileAccess.READ)
    if f:
        var parsed = JSON.parse_string(f.get_as_text())
        if parsed is Dictionary:
            m["map_data"] = parsed
    selected_map = m

func _build_ui() -> void:
    var bg := ColorRect.new()
    bg.color = Color("#100a07")
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(bg)
    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    margin.add_theme_constant_override("margin_left", 12)
    margin.add_theme_constant_override("margin_right", 12)
    margin.add_theme_constant_override("margin_top", 8)
    margin.add_theme_constant_override("margin_bottom", 8)
    add_child(margin)
    var root := VBoxContainer.new()
    root.add_theme_constant_override("separation", 7)
    margin.add_child(root)
    var header := HBoxContainer.new()
    root.add_child(header)
    var title := Label.new()
    title.text = "♛  SKIRMISH  •  စစ်ပွဲပြင်ဆင်ခြင်း"
    title.add_theme_font_size_override("font_size", 24)
    title.add_theme_color_override("font_color", GOLD)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    header.add_child(title)
    _button(header, "MAIN MENU", func(): get_tree().change_scene_to_file("res://scenes/main.tscn"), 120)

    var body := HBoxContainer.new()
    body.size_flags_vertical = Control.SIZE_EXPAND_FILL
    body.add_theme_constant_override("separation", 10)
    root.add_child(body)
    var left := _panel()
    left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    left.size_flags_stretch_ratio = 1.55
    left.size_flags_vertical = Control.SIZE_EXPAND_FILL
    body.add_child(left)
    var left_box := VBoxContainer.new()
    left_box.add_theme_constant_override("separation", 4)
    left.add_child(left_box)
    var slot_header := Label.new()
    slot_header.text = "PLAYER SLOTS  •  ကစားသမားနေရာများ (8)"
    slot_header.add_theme_color_override("font_color", GOLD)
    slot_header.add_theme_font_size_override("font_size", 14)
    left_box.add_child(slot_header)
    var slot_scroll := ScrollContainer.new()
    slot_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    slot_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    left_box.add_child(slot_scroll)
    slot_rows = VBoxContainer.new()
    slot_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    slot_rows.add_theme_constant_override("separation", 3)
    slot_scroll.add_child(slot_rows)
    _refresh_slots()

    var settings := HBoxContainer.new()
    settings.add_theme_constant_override("separation", 10)
    left_box.add_child(settings)
    var speed_box := VBoxContainer.new()
    speed_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    settings.add_child(speed_box)
    _small_label(speed_box, "GAME SPEED")
    speed_picker = OptionButton.new()
    for s in ["1.0x", "1.5x", "2.0x"]: speed_picker.add_item(s)
    speed_picker.select(0)
    speed_box.add_child(speed_picker)
    var gold_box := VBoxContainer.new()
    gold_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    settings.add_child(gold_box)
    _small_label(gold_box, "STARTING GOLD")
    gold_picker = OptionButton.new()
    for g in ["10,000", "20,000", "40,000"]: gold_picker.add_item(g)
    gold_picker.select(0)
    gold_box.add_child(gold_picker)
    var ai_box := VBoxContainer.new()
    ai_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    settings.add_child(ai_box)
    _small_label(ai_box, "AI DIFFICULTY")
    ai_picker = OptionButton.new()
    for difficulty in ["Easy", "Normal", "Hard"]: ai_picker.add_item(difficulty)
    ai_picker.select(2)
    ai_box.add_child(ai_picker)

    var right := _panel()
    right.custom_minimum_size.x = 360
    right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    right.size_flags_stretch_ratio = 1.0
    right.size_flags_vertical = Control.SIZE_EXPAND_FILL
    body.add_child(right)
    var right_box := VBoxContainer.new()
    right_box.add_theme_constant_override("separation", 6)
    right.add_child(right_box)
    var map_button := Button.new()
    map_button.text = "SELECT MAP  •  မြေပုံရွေးရန်"
    map_button.custom_minimum_size.y = 38
    _style_button(map_button)
    map_button.pressed.connect(_open_map_picker)
    right_box.add_child(map_button)
    var click_target_row := HBoxContainer.new()
    right_box.add_child(click_target_row)
    _small_label(click_target_row, "MAP CLICK ASSIGNS TO")
    map_click_target_picker = OptionButton.new()
    for i in range(8): map_click_target_picker.add_item("Player %d" % (i + 1), i)
    map_click_target_picker.item_selected.connect(_on_map_click_target_changed)
    map_click_target_picker.select(0)
    click_target_row.add_child(map_click_target_picker)
    map_preview = TextureRect.new()
    map_preview.custom_minimum_size = Vector2(0, 190)
    map_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
    map_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    map_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    map_preview.mouse_filter = Control.MOUSE_FILTER_STOP
    map_preview.gui_input.connect(_on_map_preview_input)
    right_box.add_child(map_preview)
    spawn_overlay = SpawnMarkerOverlay.new()
    spawn_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    spawn_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
    map_preview.add_child(spawn_overlay)
    map_preview.resized.connect(_draw_spawn_markers)
    map_name_label = Label.new()
    map_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    map_name_label.add_theme_font_size_override("font_size", 18)
    map_name_label.add_theme_color_override("font_color", GOLD)
    right_box.add_child(map_name_label)
    map_meta_label = Label.new()
    map_meta_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    map_meta_label.add_theme_font_size_override("font_size", 11)
    map_meta_label.add_theme_color_override("font_color", CREAM)
    right_box.add_child(map_meta_label)
    _refresh_map_preview()
    var victory := _panel()
    right_box.add_child(victory)
    var victory_box := VBoxContainer.new()
    victory.add_child(victory_box)
    _small_label(victory_box, "VICTORY CONDITION")
    var standard := OptionButton.new()
    standard.add_item("Standard")
    standard.disabled = true
    victory_box.add_child(standard)
    var note := Label.new()
    note.text = "Standard victory only"
    note.add_theme_font_size_override("font_size", 10)
    note.add_theme_color_override("font_color", Color("#cbb58f"))
    note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    victory_box.add_child(note)
    var actions := HBoxContainer.new()
    actions.add_theme_constant_override("separation", 6)
    right_box.add_child(actions)
    _button(actions, "MAIN MENU", func(): get_tree().change_scene_to_file("res://scenes/main.tscn"), 110)
    _button(actions, "⚔ PLAY GAME", _play_game, 130)
    status_label = Label.new()
    status_label.text = "Choose players, teams and unique spawn points."
    status_label.add_theme_font_size_override("font_size", 10)
    status_label.add_theme_color_override("font_color", Color("#d9bd83"))
    root.add_child(status_label)
    _build_map_dialog()

func _refresh_slots() -> void:
    if not is_instance_valid(slot_rows): return
    for c in slot_rows.get_children(): c.queue_free()
    for i in range(8):
        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 4)
        slot_rows.add_child(row)
        var num := Label.new()
        num.text = str(i + 1)
        num.custom_minimum_size.x = 20
        num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        num.add_theme_color_override("font_color", GOLD)
        row.add_child(num)
        var type := OptionButton.new()
        for t in ["Human", "Computer", "Open"]: type.add_item(t)
        type.select(["Human", "Computer", "Open"].find(players[i].type))
        type.custom_minimum_size.x = 100
        type.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        type.item_selected.connect(func(idx): _set_player(i, "type", ["Human", "Computer", "Open"][idx]))
        row.add_child(type)
        var faction := OptionButton.new()
        for f in FACTIONS: faction.add_item(f)
        faction.select(FACTIONS.find(players[i].faction))
        faction.custom_minimum_size.x = 85
        faction.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        faction.item_selected.connect(func(idx): _set_player(i, "faction", FACTIONS[idx]))
        row.add_child(faction)
        var color_btn := Button.new()
        color_btn.custom_minimum_size = Vector2(30, 32)
        color_btn.text = " "
        color_btn.modulate = COLORS[int(players[i].color)]
        color_btn.tooltip_text = "Change player color"
        color_btn.pressed.connect(func(): _cycle_color(i))
        row.add_child(color_btn)
        var team := OptionButton.new()
        for t in ["None", "Team 1", "Team 2", "Team 3", "Team 4"]: team.add_item(t)
        team.select(int(players[i].team))
        team.custom_minimum_size.x = 85
        team.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        team.item_selected.connect(func(idx): _set_player(i, "team", idx))
        row.add_child(team)
        var spawn := OptionButton.new()
        spawn.add_item("Spawn: Auto", -1)
        var spawns: Array = selected_map.get("map_data", {}).get("spawns", [])
        for s in spawns: spawn.add_item("Spawn %d" % int(s.id), int(s.id) - 1)
        var current := int(players[i].spawn)
        spawn.select(0)
        for opt in range(spawn.item_count):
            if spawn.get_item_id(opt) == current: spawn.select(opt)
        spawn.custom_minimum_size.x = 92
        spawn.item_selected.connect(func(idx): _on_spawn_dropdown_selected(i, spawn.get_item_id(idx)))
        spawn.disabled = players[i].type == "Open"
        row.add_child(spawn)

func _on_spawn_dropdown_selected(player_index: int, spawn_id: int) -> void:
    selected_spawn_slot = player_index
    if is_instance_valid(map_click_target_picker):
        map_click_target_picker.select(player_index)
    if spawn_id >= 0:
        for other_index in range(players.size()):
            if other_index != player_index and players[other_index].type != "Open" and int(players[other_index].spawn) == spawn_id:
                status_label.text = "Spawn %d is already assigned to Player %d." % [spawn_id + 1, other_index + 1]
                _refresh_slots()
                _draw_spawn_markers()
                return
    _set_player(player_index, "spawn", spawn_id)

func _set_player(index: int, key: String, value) -> void:
    players[index][key] = value
    if key == "type" and value == "Open": players[index].spawn = -1
    if key == "type" and value != "Open" and int(players[index].spawn) < 0:
        var spawn_list: Array = selected_map.get("map_data", {}).get("spawns", [])
        for spawn_index in range(spawn_list.size()):
            var taken := false
            for other_index in range(players.size()):
                if other_index != index and players[other_index].type != "Open" and int(players[other_index].spawn) == spawn_index:
                    taken = true
                    break
            if not taken:
                players[index].spawn = spawn_index
                break
    _refresh_slots()
    _draw_spawn_markers()

func _cycle_color(index: int) -> void:
    players[index].color = (int(players[index].color) + 1) % COLORS.size()
    _refresh_slots()
    _draw_spawn_markers()

func _open_map_picker() -> void:
    if not is_instance_valid(map_dialog):
        _build_map_dialog()
    map_dialog.popup_centered(Vector2i(850, 570))
    map_dialog.grab_focus()

func _build_map_dialog() -> void:
    map_dialog = Window.new()
    map_dialog.title = "SELECT BATTLEFIELD  •  မြေပုံရွေးရန်"
    map_dialog.size = Vector2i(850, 570)
    map_dialog.min_size = Vector2i(600, 400)
    map_dialog.close_requested.connect(func(): map_dialog.hide())
    add_child(map_dialog)
    var root := VBoxContainer.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.add_theme_constant_override("separation", 8)
    map_dialog.add_child(root)
    var tabs := TabContainer.new()
    tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
    root.add_child(tabs)
    var official_page := VBoxContainer.new()
    tabs.add_child(official_page)
    tabs.set_tab_title(0, "OFFICIAL MAPS")
    _add_map_choice(official_page, "River Crown Valley", "126 × 126  •  8 Spawn Slots  •  Land", "res://assets/official_frontier_map.png", true)
    var unofficial_page := VBoxContainer.new()
    tabs.add_child(unofficial_page)
    tabs.set_tab_title(1, "UNOFFICIAL MAPS")
    _load_unofficial_choices(unofficial_page)
    _button(root, "CONFIRM MAP", func(): map_dialog.hide(); _refresh_map_preview(); _refresh_slots(), 150)

func _add_map_choice(parent: VBoxContainer, title_text: String, detail: String, image_path: String, official: bool, path: String = "") -> void:
    var b := Button.new()
    b.custom_minimum_size.y = 86
    b.text = ""
    _style_button(b)
    var row := HBoxContainer.new()
    row.mouse_filter = Control.MOUSE_FILTER_IGNORE
    b.add_child(row)
    var img := TextureRect.new()
    img.texture = load(image_path)
    img.custom_minimum_size = Vector2(120, 70)
    img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    img.mouse_filter = Control.MOUSE_FILTER_IGNORE
    row.add_child(img)
    var labels := VBoxContainer.new()
    labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
    row.add_child(labels)
    var title := Label.new()
    title.text = title_text + ("  •  OFFICIAL" if official else "  •  UNOFFICIAL")
    title.add_theme_color_override("font_color", GOLD)
    labels.add_child(title)
    var meta := Label.new()
    meta.text = detail
    meta.add_theme_color_override("font_color", CREAM)
    labels.add_child(meta)
    b.pressed.connect(func(): _choose_map(title_text, image_path, official, path))
    parent.add_child(b)

func _load_unofficial_choices(parent: VBoxContainer) -> void:
    var dir := "user://maps"
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
    var files := DirAccess.get_files_at(dir)
    var found := false
    for file_name in files:
        if file_name.get_extension().to_lower() != "json": continue
        var path := dir + "/" + file_name
        var f := FileAccess.open(path, FileAccess.READ)
        if not f: continue
        var d = JSON.parse_string(f.get_as_text())
        if not d is Dictionary: continue
        found = true
        var preview := "res://assets/official_frontier_map.png"
        _add_map_choice(parent, str(d.get("name", file_name.get_basename())), "%d × %d  •  %d Spawn Slots" % [int(d.get("width",82)), int(d.get("height",82)), d.get("spawns",[]).size()], preview, false, path)
    if not found:
        var empty := Label.new()
        empty.text = "No unofficial maps yet. Create or import maps in Map Manager."
        empty.add_theme_color_override("font_color", CREAM)
        parent.add_child(empty)

func _choose_map(title_text: String, image_path: String, official: bool, path: String) -> void:
    var d: Dictionary = {}
    if official:
        d = OFFICIAL[0].duplicate(true)
        var f := FileAccess.open(d.data, FileAccess.READ)
        if f:
            var parsed = JSON.parse_string(f.get_as_text())
            if parsed is Dictionary: d.map_data = parsed
    else:
        var f := FileAccess.open(path, FileAccess.READ)
        if f:
            var parsed = JSON.parse_string(f.get_as_text())
            if parsed is Dictionary: d.map_data = parsed
        d.name = title_text
        d.width = int(d.get("map_data", {}).get("width",82))
        d.height = int(d.get("map_data", {}).get("height",82))
        d.preview = image_path
        d.kind = "Unofficial"
        d.path = path
    selected_map = d
    for i in range(8): players[i].spawn = i if i < selected_map.get("map_data", {}).get("spawns", []).size() else -1
    _refresh_slots()
    _refresh_map_preview()

func _refresh_map_preview() -> void:
    if not is_instance_valid(map_preview): return
    var path := str(selected_map.get("preview", "res://assets/official_frontier_map.png"))
    map_preview.texture = load(path) if ResourceLoader.exists(path) else load("res://assets/official_frontier_map.png")
    map_name_label.text = str(selected_map.get("name", "Unknown Map"))
    var count: int = selected_map.get("map_data", {}).get("spawns", []).size()
    map_meta_label.text = "%d × %d  |  %d Spawn Slots  |  %s" % [int(selected_map.get("width",126)), int(selected_map.get("height",126)), count, str(selected_map.get("kind","Official"))]
    _draw_spawn_markers()

func _draw_spawn_markers() -> void:
    if not is_instance_valid(spawn_overlay): return
    spawn_overlay.marker_points.clear()
    spawn_overlay.marker_colors.clear()
    spawn_overlay.marker_selected.clear()
    var spawns: Array = selected_map.get("map_data", {}).get("spawns", [])
    var side := minf(map_preview.size.x, map_preview.size.y)
    var x_offset := (map_preview.size.x - side) * 0.5
    var y_offset := (map_preview.size.y - side) * 0.5
    for i in range(spawns.size()):
        var spawn_id := int(spawns[i].get("id", i + 1))
        var p := Vector2(
            x_offset + (float(spawns[i].get("x", 0)) / maxf(float(selected_map.get("width",126)-1),1.0)) * side,
            y_offset + (float(spawns[i].get("y", 0)) / maxf(float(selected_map.get("height",126)-1),1.0)) * side
        )
        var marker_color := Color("#d8ad55")
        var is_selected := false
        for player_index in range(players.size()):
            if players[player_index].type != "Open" and int(players[player_index].spawn) == spawn_id - 1:
                marker_color = COLORS[int(players[player_index].color) % COLORS.size()]
                if player_index == selected_spawn_slot:
                    is_selected = true
                break
        spawn_overlay.marker_points.append(p)
        spawn_overlay.marker_colors.append(marker_color)
        spawn_overlay.marker_selected.append(is_selected)
    spawn_overlay.queue_redraw()

func _on_map_click_target_changed(index: int) -> void:
    selected_spawn_slot = index
    _draw_spawn_markers()

func _on_map_preview_input(event: InputEvent) -> void:
    if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        var spawns: Array = selected_map.get("map_data", {}).get("spawns", [])
        if spawns.is_empty(): return
        var preview_size := map_preview.size
        var side := minf(preview_size.x, preview_size.y)
        var x_offset := (preview_size.x - side) * 0.5
        var local_x := clampf(event.position.x - x_offset, 0.0, side)
        var local_y := clampf(event.position.y, 0.0, side)
        var clicked := Vector2(local_x / maxf(side,1.0) * int(selected_map.get("width",126)), local_y / maxf(side,1.0) * int(selected_map.get("height",126)))
        var best := -1
        var best_dist := INF
        for i in range(spawns.size()):
            var p := Vector2(float(spawns[i].x), float(spawns[i].y))
            var dist := p.distance_to(clicked)
            if dist < best_dist: best_dist = dist; best = i
        if best >= 0:
            var active := _active_player_indices()
            if active.size() > 0:
                var idx: int = selected_spawn_slot
                if players[idx].type == "Open":
                    status_label.text = "Player %d is Open. Set the slot to Human or Computer first." % (idx + 1)
                    return
                for other_index in range(players.size()):
                    if other_index != idx and players[other_index].type != "Open" and int(players[other_index].spawn) == best:
                        status_label.text = "Spawn %d is already assigned to Player %d." % [best + 1, other_index + 1]
                        return
                players[idx].spawn = best
                selected_spawn_slot = idx
                if is_instance_valid(map_click_target_picker):
                    map_click_target_picker.select(idx)
                _refresh_slots()
                _draw_spawn_markers()
                status_label.text = "Player %d assigned to Spawn %d" % [idx+1,best+1]

func _active_player_indices() -> Array[int]:
    var result: Array[int] = []
    for i in range(8):
        if players[i].type != "Open": result.append(i)
    return result

func _play_game() -> void:
    var active := _active_player_indices()
    if active.is_empty() or players[0].type != "Human":
        status_label.text = "Player 1 must be Human to start."
        return
    var has_computer := false
    for player_index in active:
        if players[player_index].type == "Computer":
            has_computer = true
            break
    if not has_computer:
        status_label.text = "Add at least one Computer opponent to start a skirmish."
        return
    var used := {}
    for i in active:
        var s := int(players[i].spawn)
        if s >= 0:
            if used.has(s):
                status_label.text = "Spawn conflict: Player %d and another player share Spawn %d" % [i+1,s+1]
                return
            used[s] = true
    if active.size() > selected_map.get("map_data", {}).get("spawns", []).size():
        status_label.text = "Selected map does not have enough spawn points. Choose another map or edit its spawns."
        return
    MapSession.selected_path = str(selected_map.get("path", ""))
    MapSession.set_meta("skirmish_settings", {"players":players.duplicate(true), "starting_gold":[10000,20000,40000][gold_picker.selected], "game_speed":[1.0,1.5,2.0][speed_picker.selected], "ai_difficulty":["Easy","Normal","Hard"][ai_picker.selected], "map_name":selected_map.get("name","River Crown Valley"), "map_data":selected_map.get("map_data", {}).duplicate(true), "map_preview":str(selected_map.get("preview","res://assets/official_frontier_map.png")), "victory":"Standard"})

    status_label.text = "Loading battlefield..."
    var game_scene := ResourceLoader.load("res://scenes/game.tscn") as PackedScene
    if game_scene == null:
        status_label.text = "Cannot load Game Scene. Check Godot Output for script/scene errors."
        push_error("Burma: Last Kings: Failed to load res://scenes/game.tscn")
        return
    var change_error: Error = get_tree().change_scene_to_packed(game_scene)
    if change_error != OK:
        status_label.text = "Could not enter battlefield. Scene error: %s" % error_string(change_error)
        push_error("Burma: Last Kings: change_scene_to_packed failed: %s" % error_string(change_error))

func _panel() -> PanelContainer:
    var p := PanelContainer.new()
    var s := StyleBoxFlat.new()
    s.bg_color = PANEL
    s.border_color = Color("#9b6b32")
    s.set_border_width_all(2)
    s.set_corner_radius_all(7)
    s.content_margin_left = 8; s.content_margin_right = 8; s.content_margin_top = 7; s.content_margin_bottom = 7
    p.add_theme_stylebox_override("panel", s)
    return p

func _small_label(parent: Node, value: String) -> void:
    var l := Label.new(); l.text = value; l.add_theme_font_size_override("font_size", 10); l.add_theme_color_override("font_color", GOLD); parent.add_child(l)

func _button(parent: Node, value: String, callback: Callable, min_width: float = 0) -> Button:
    var b := Button.new(); b.text = value; b.custom_minimum_size = Vector2(min_width, 40); _style_button(b); b.pressed.connect(callback); parent.add_child(b); return b

func _style_button(b: Button) -> void:
    var n := StyleBoxFlat.new(); n.bg_color = Color("#54351f"); n.border_color = Color("#b68a45"); n.set_border_width_all(1); n.set_corner_radius_all(5)
    var h := n.duplicate() as StyleBoxFlat; h.bg_color = Color("#704a29"); h.border_color = Color("#e3bd6b")
    b.add_theme_stylebox_override("normal",n); b.add_theme_stylebox_override("hover",h); b.add_theme_stylebox_override("pressed",h)
    b.add_theme_color_override("font_color",CREAM); b.add_theme_color_override("font_hover_color",Color.WHITE)
