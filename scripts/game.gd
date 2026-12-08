extends Node2D

const GOLD := Color("#e2b65e")
const CREAM := Color("#f0dfbd")
const PLAYER_COLORS := [Color("#d93636"), Color("#2875d5"), Color("#3b9b55"), Color("#e0bd35"), Color("#9b59b6"), Color("#27a7a7"), Color("#d47a35"), Color("#d7d7d7")]
const UNIT_MOVE_SPEED := 115.0
const UNIT_TAP_RADIUS := 28.0

var settings: Dictionary = {}
var map_data: Dictionary = {}
var map_sprite: Sprite2D
var camera: Camera2D
var world_markers: Node2D
var units_container: Node2D
var hud_layer: CanvasLayer
var gold_label: Label
var status_label: Label
var selection_label: Label
var units_label: Label
var zoom_value := 1.0
var drag_active := false
var last_pointer := Vector2.ZERO
var touch_points: Dictionary = {}
var pinch_distance := 0.0
var mouse_press_position := Vector2.ZERO
var touch_press_position := Vector2.ZERO
var selected_unit: BattleUnit

func _ready() -> void:
    settings = get_node("/root/MapSession").get_meta("skirmish_settings", {})
    map_data = settings.get("map_data", {})
    _build_world()
    _build_hud()
    _spawn_test_units()
    _update_hud()

func _build_world() -> void:
    var preview_path := str(settings.get("map_preview", "res://assets/official_frontier_map.png"))
    var texture: Texture2D = load(preview_path) if ResourceLoader.exists(preview_path) else load("res://assets/official_frontier_map.png")
    map_sprite = Sprite2D.new()
    map_sprite.texture = texture
    map_sprite.centered = true
    add_child(map_sprite)

    camera = Camera2D.new()
    camera.position = Vector2.ZERO
    camera.zoom = Vector2.ONE
    camera.position_smoothing_enabled = false
    add_child(camera)
    camera.make_current()

    world_markers = Node2D.new()
    add_child(world_markers)
    units_container = Node2D.new()
    add_child(units_container)
    _draw_spawn_markers()

func _draw_spawn_markers() -> void:
    for child in world_markers.get_children():
        child.queue_free()
    var spawns: Array = map_data.get("spawns", [])
    var players: Array = settings.get("players", [])
    var map_width := maxf(float(map_data.get("width", 126) - 1), 1.0)
    var map_height := maxf(float(map_data.get("height", 126) - 1), 1.0)
    var texture_size := map_sprite.texture.get_size() if map_sprite.texture else Vector2(1024, 1024)
    for i in range(spawns.size()):
        var spawn: Dictionary = spawns[i]
        var marker := Marker.new()
        marker.position = _map_cell_to_world(float(spawn.get("x", 0)), float(spawn.get("y", 0)), map_width, map_height, texture_size)
        marker.player_number = i + 1
        marker.tint = Color("#d8ad55")
        for p in players:
            if p.get("type", "Open") != "Open" and int(p.get("spawn", -1)) == i:
                var color_index := int(p.get("color", 0)) % PLAYER_COLORS.size()
                marker.tint = PLAYER_COLORS[color_index]
                marker.is_human = p.get("type", "") == "Human"
                marker.faction_name = str(p.get("faction", ""))
                break
        world_markers.add_child(marker)

func _map_cell_to_world(x: float, y: float, map_width: float, map_height: float, texture_size: Vector2) -> Vector2:
    return Vector2((x / map_width - 0.5) * texture_size.x, (y / map_height - 0.5) * texture_size.y)

func _get_human_spawn_position() -> Vector2:
    var players: Array = settings.get("players", [])
    var spawns: Array = map_data.get("spawns", [])
    for player in players:
        if player.get("type", "") == "Human":
            var spawn_index := int(player.get("spawn", -1))
            if spawn_index >= 0 and spawn_index < spawns.size():
                var spawn: Dictionary = spawns[spawn_index]
                var map_width := maxf(float(map_data.get("width", 126) - 1), 1.0)
                var map_height := maxf(float(map_data.get("height", 126) - 1), 1.0)
                var texture_size := map_sprite.texture.get_size() if map_sprite.texture else Vector2(1024, 1024)
                return _map_cell_to_world(float(spawn.get("x", 0)), float(spawn.get("y", 0)), map_width, map_height, texture_size)
    return Vector2.ZERO

func _spawn_test_units() -> void:
    var base_position := _get_human_spawn_position()
    var unit := BattleUnit.new()
    unit.unit_name = "Swordsman"
    unit.owner_color = PLAYER_COLORS[0]
    unit.position = base_position + Vector2(35, 38)
    units_container.add_child(unit)
    var second := BattleUnit.new()
    second.unit_name = "Swordsman"
    second.owner_color = PLAYER_COLORS[0]
    second.position = base_position + Vector2(-8, 48)
    units_container.add_child(second)
    var third := BattleUnit.new()
    third.unit_name = "Swordsman"
    third.owner_color = PLAYER_COLORS[0]
    third.position = base_position + Vector2(62, 65)
    units_container.add_child(third)

class Marker:
    extends Node2D
    var player_number := 1
    var tint := Color("#d8ad55")
    var is_human := false
    var faction_name := ""

    func _draw() -> void:
        draw_circle(Vector2(0, 3), 18, Color(0, 0, 0, 0.45))
        draw_circle(Vector2.ZERO, 15, Color("#21140e"))
        draw_circle(Vector2.ZERO, 11, tint)
        draw_arc(Vector2.ZERO, 12, 0, TAU, 32, Color("#fff0c8"), 2)
        var font := ThemeDB.fallback_font
        var label := str(player_number)
        var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
        draw_string(font, Vector2(-width * 0.5, 5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
        if is_human:
            draw_arc(Vector2.ZERO, 20, 0, TAU, 32, Color("#fff0b2"), 2)

class BattleUnit:
    extends Node2D
    const MOVE_SPEED := 115.0
    var unit_name := "Swordsman"
    var owner_color := Color("#d93636")
    var hp := 180
    var max_hp := 180
    var move_target := Vector2.ZERO
    var has_move_target := false
    var is_selected := false

    func _process(delta: float) -> void:
        if has_move_target:
            var offset := move_target - position
            if offset.length() <= 3.0:
                position = move_target
                has_move_target = false
            else:
                position += offset.normalized() * minf(MOVE_SPEED * delta, offset.length())
            queue_redraw()

    func move_to(destination: Vector2) -> void:
        move_target = destination
        has_move_target = true

    func _draw() -> void:
        if has_move_target:
            draw_arc(move_target - position, 8, 0, TAU, 20, Color("#f4df9b"), 2)
        draw_circle(Vector2(0, 4), 15, Color(0, 0, 0, 0.35))
        draw_circle(Vector2.ZERO, 12, owner_color.darkened(0.25))
        draw_circle(Vector2(0, -2), 8, Color("#e9d6b5"))
        draw_line(Vector2(-5, -9), Vector2(5, -9), Color("#fff0c8"), 2)
        draw_rect(Rect2(-13, -22, 26, 4), Color("#291b16"))
        draw_rect(Rect2(-12, -21, 24.0 * float(hp) / float(max_hp), 2), Color("#61c66b"))
        if is_selected:
            draw_arc(Vector2(0, 4), 18, 0, TAU, 32, Color("#fff1a8"), 2.5)

func _build_hud() -> void:
    hud_layer = CanvasLayer.new()
    add_child(hud_layer)
    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    hud_layer.add_child(root)

    var top := PanelContainer.new()
    top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    top.offset_bottom = 54
    top.add_theme_stylebox_override("panel", _panel_style())
    root.add_child(top)
    var top_row := HBoxContainer.new()
    top_row.add_theme_constant_override("separation", 12)
    top.add_child(top_row)
    var title := Label.new()
    title.text = "♛  BURMA: LAST KINGS"
    title.add_theme_color_override("font_color", GOLD)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    top_row.add_child(title)
    gold_label = Label.new()
    gold_label.add_theme_color_override("font_color", Color("#f5d77e"))
    top_row.add_child(gold_label)
    units_label = Label.new()
    units_label.text = "UNITS  3 / 180"
    units_label.add_theme_color_override("font_color", CREAM)
    top_row.add_child(units_label)
    _add_button(top_row, "Ⅱ MENU", _open_pause_menu, 92)

    selection_label = Label.new()
    selection_label.text = "No unit selected"
    selection_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    selection_label.offset_left = 12
    selection_label.offset_right = -12
    selection_label.offset_top = -112
    selection_label.offset_bottom = -82
    selection_label.add_theme_color_override("font_color", Color("#fff0c8"))
    selection_label.add_theme_font_size_override("font_size", 15)
    root.add_child(selection_label)

    var bottom := PanelContainer.new()
    bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    bottom.offset_top = -76
    bottom.add_theme_stylebox_override("panel", _panel_style())
    root.add_child(bottom)
    var bottom_row := HBoxContainer.new()
    bottom_row.add_theme_constant_override("separation", 8)
    bottom.add_child(bottom_row)
    var map_name := Label.new()
    map_name.text = str(settings.get("map_name", "Battlefield"))
    map_name.add_theme_color_override("font_color", GOLD)
    map_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    bottom_row.add_child(map_name)
    _add_button(bottom_row, "−", func(): _change_zoom(-0.15), 44)
    _add_button(bottom_row, "+", func(): _change_zoom(0.15), 44)
    _add_button(bottom_row, "CENTER", _center_camera, 82)

    status_label = Label.new()
    status_label.text = "Tap unit: select  •  Tap ground: move  •  Drag: camera"
    status_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
    status_label.offset_left = 12
    status_label.offset_bottom = -82
    status_label.add_theme_color_override("font_color", CREAM)
    status_label.add_theme_font_size_override("font_size", 12)
    root.add_child(status_label)

func _panel_style() -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = Color("#21140e", 0.94)
    style.border_color = Color("#9b6b32")
    style.set_border_width_all(1)
    style.set_corner_radius_all(6)
    style.content_margin_left = 10
    style.content_margin_right = 10
    style.content_margin_top = 5
    style.content_margin_bottom = 5
    return style

func _add_button(parent: Node, text_value: String, callback: Callable, width: float) -> void:
    var button := Button.new()
    button.text = text_value
    button.custom_minimum_size = Vector2(width, 38)
    button.pressed.connect(callback)
    parent.add_child(button)

func _update_hud() -> void:
    if is_instance_valid(gold_label):
        gold_label.text = "GOLD  %s" % _format_gold(int(settings.get("starting_gold", 10000)))

func _format_gold(value: int) -> String:
    var raw := str(value)
    var result := ""
    while raw.length() > 3:
        result = "," + raw.substr(raw.length() - 3, 3) + result
        raw = raw.substr(0, raw.length() - 3)
    return raw + result

func _change_zoom(amount: float) -> void:
    zoom_value = clampf(zoom_value + amount, 0.55, 2.2)
    camera.zoom = Vector2.ONE * zoom_value

func _center_camera() -> void:
    camera.position = Vector2.ZERO
    zoom_value = 1.0
    camera.zoom = Vector2.ONE

func _screen_to_world(screen_position: Vector2) -> Vector2:
    return get_canvas_transform().affine_inverse() * screen_position

func _select_or_move(screen_position: Vector2) -> void:
    var world_position := _screen_to_world(screen_position)
    var tapped_unit: BattleUnit
    var closest_distance := UNIT_TAP_RADIUS
    for child in units_container.get_children():
        var unit := child as BattleUnit
        var distance := unit.position.distance_to(world_position)
        if distance < closest_distance:
            closest_distance = distance
            tapped_unit = unit
    if tapped_unit != null:
        if is_instance_valid(selected_unit):
            selected_unit.is_selected = false
            selected_unit.queue_redraw()
        selected_unit = tapped_unit
        selected_unit.is_selected = true
        selected_unit.queue_redraw()
        selection_label.text = "%s  •  HP %d / %d" % [selected_unit.unit_name, selected_unit.hp, selected_unit.max_hp]
    elif is_instance_valid(selected_unit):
        selected_unit.move_to(world_position)
        selection_label.text = "%s  •  Moving" % selected_unit.unit_name

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_LEFT:
            if event.pressed:
                drag_active = true
                mouse_press_position = event.position
                last_pointer = event.position
            else:
                if drag_active and mouse_press_position.distance_to(event.position) < 10.0:
                    _select_or_move(event.position)
                drag_active = false
        elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
            _change_zoom(0.1)
        elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
            _change_zoom(-0.1)
    elif event is InputEventMouseMotion and drag_active:
        camera.position -= event.relative / zoom_value
    elif event is InputEventScreenTouch:
        if event.pressed:
            touch_points[event.index] = event.position
            if touch_points.size() == 2:
                var points: Array = touch_points.values()
                pinch_distance = points[0].distance_to(points[1])
            elif touch_points.size() == 1:
                touch_press_position = event.position
                last_pointer = event.position
        else:
            if touch_points.has(event.index) and touch_points.size() == 1 and touch_press_position.distance_to(event.position) < 12.0:
                _select_or_move(event.position)
            touch_points.erase(event.index)
            if touch_points.size() < 2:
                pinch_distance = 0.0
            if touch_points.size() == 1:
                last_pointer = touch_points.values()[0]
    elif event is InputEventScreenDrag:
        if not touch_points.has(event.index):
            return
        var previous_position: Vector2 = touch_points[event.index]
        touch_points[event.index] = event.position
        if touch_points.size() >= 2:
            var points: Array = touch_points.values()
            var new_distance: float = points[0].distance_to(points[1])
            if pinch_distance > 0.0 and new_distance > 0.0:
                var zoom_factor: float = new_distance / pinch_distance
                zoom_value = clampf(zoom_value * zoom_factor, 0.55, 2.2)
                camera.zoom = Vector2.ONE * zoom_value
            pinch_distance = new_distance
        elif touch_points.size() == 1:
            if touch_press_position.distance_to(event.position) >= 12.0:
                camera.position -= (event.position - previous_position) / zoom_value

func _open_pause_menu() -> void:
    var dialog := ConfirmationDialog.new()
    dialog.title = "PAUSE MENU"
    dialog.dialog_text = "Return to Skirmish Setup?"
    dialog.ok_button_text = "RETURN"
    dialog.cancel_button_text = "CONTINUE"
    dialog.confirmed.connect(func(): get_tree().change_scene_to_file("res://scenes/skirmish.tscn"))
    hud_layer.add_child(dialog)
    dialog.popup_centered()
