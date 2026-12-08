extends Node2D

const GOLD := Color("#e2b65e")
const CREAM := Color("#f0dfbd")
const PLAYER_COLORS := [Color("#d93636"), Color("#2875d5"), Color("#3b9b55"), Color("#e0bd35"), Color("#9b59b6"), Color("#27a7a7"), Color("#d47a35"), Color("#d7d7d7")]
const TILE_W := 48.0
const TILE_H := 24.0
const UNIT_SPEED := 115.0
const ZOOM_MIN := 0.28
const ZOOM_MAX := 2.20
const BUILDINGS := {
    "Barracks": {"texture":"barracks", "cost":1200, "size":Vector2(1.8, 1.8)},
    "Tower": {"texture":"watch_tower", "cost":600, "size":Vector2(1.15, 1.6)},
    "Stable": {"texture":"stable", "cost":1500, "size":Vector2(1.8, 1.8)},
    "Workshop": {"texture":"siege_workshop", "cost":1800, "size":Vector2(1.9, 1.9)}
}

var settings: Dictionary = {}
var map_data: Dictionary = {}
var camera: Camera2D
var terrain_layer: TerrainLayer
var buildings_layer: Node2D
var units_layer: Node2D
var hud_layer: CanvasLayer
var gold_label: Label
var units_label: Label
var selection_label: Label
var status_label: Label
var build_panel: PanelContainer
var gold := 10000
var zoom_value := 0.75
var selected_unit: BattleUnit
var selected_building: BattleBuilding
var build_mode := ""
var touch_points: Dictionary = {}
var pinch_distance := 0.0
var touch_start := Vector2.ZERO
var touch_moved := false
var mouse_down := false
var mouse_start := Vector2.ZERO
var player_spawn := Vector2i(12, 25)

func _ready() -> void:
    settings = get_node("/root/MapSession").get_meta("skirmish_settings", {})
    map_data = settings.get("map_data", {})
    if map_data.is_empty():
        var file := FileAccess.open("res://assets/official_frontier_map.json", FileAccess.READ)
        if file:
            var parsed = JSON.parse_string(file.get_as_text())
            if parsed is Dictionary:
                map_data = parsed
    gold = int(settings.get("starting_gold", 10000))
    _find_player_spawn()
    _build_world()
    _build_hud()
    _update_hud()
    call_deferred("_center_on_player")

func _find_player_spawn() -> void:
    var players: Array = settings.get("players", [])
    var spawns: Array = map_data.get("spawns", [])
    for player in players:
        if player.get("type", "") == "Human":
            var index := int(player.get("spawn", 0))
            if index >= 0 and index < spawns.size():
                player_spawn = Vector2i(int(spawns[index].get("x", 12)), int(spawns[index].get("y", 25)))
                return

func _build_world() -> void:
    terrain_layer = TerrainLayer.new()
    terrain_layer.map_data = map_data
    add_child(terrain_layer)
    buildings_layer = Node2D.new()
    add_child(buildings_layer)
    units_layer = Node2D.new()
    add_child(units_layer)
    camera = Camera2D.new()
    camera.zoom = Vector2.ONE * zoom_value
    add_child(camera)
    camera.make_current()

func _create_starting_bases() -> void:
    var players: Array = settings.get("players", [])
    var spawns: Array = map_data.get("spawns", [])
    for player in players:
        if player.get("type", "Open") == "Open":
            continue
        var index := int(player.get("spawn", -1))
        if index < 0 or index >= spawns.size():
            continue
        var spawn: Dictionary = spawns[index]
        var base := Vector2i(int(spawn.get("x", 0)), int(spawn.get("y", 0)))
        var color_index := int(player.get("color", index)) % PLAYER_COLORS.size()
        var tint: Color = PLAYER_COLORS[color_index]
        _add_building("Palace", "town_center", base, tint, index, 0, false)
        _add_building("Gold Mine", "gold", base + Vector2i(3, 0), tint, index, 0, false)
        _add_building("Barracks", "barracks", base + Vector2i(0, 4), tint, index, 0, false)

func _add_building(building_name: String, texture_key: String, tile: Vector2i, tint: Color, owner_index: int, cost: int, charge: bool = true) -> void:
    if charge and gold < cost:
        _set_status("Not enough gold to build %s." % building_name)
        return
    if charge:
        gold -= cost
    var building := BattleBuilding.new()
    building.building_name = building_name
    building.texture_key = texture_key
    building.owner_index = owner_index
    building.owner_color = tint
    building.tile_position = tile
    building.position = _tile_to_world(tile.x, tile.y)
    buildings_layer.add_child(building)
    _update_hud()

func _spawn_test_units() -> void:
    var base := _tile_to_world(player_spawn.x, player_spawn.y)
    for i in range(3):
        var unit := BattleUnit.new()
        unit.position = base + Vector2(-34.0 + float(i) * 34.0, 76.0 + float(i % 2) * 15.0)
        units_layer.add_child(unit)

func _tile_to_world(x: float, y: float) -> Vector2:
    return Vector2((x - y) * TILE_W * 0.5, (x + y) * TILE_H * 0.5)

func _center_on_player() -> void:
    camera.position = _tile_to_world(player_spawn.x, player_spawn.y + 4)
    camera.zoom = Vector2.ONE * zoom_value

class TerrainLayer:
    extends Node2D
    var map_data: Dictionary = {}
    var object_textures: Dictionary = {}
    const OBJECT_CHUNK_SIZE := 16
    var object_chunks: Dictionary = {}
    var last_view_signature := Vector4(INF, INF, INF, INF)
    var terrain_colors := {
        "Grass": Color("#87965b"), "Dirt": Color("#98724d"), "Path": Color("#b89a68"),
        "Rocky": Color("#777866"), "Water": Color("#477f91"), "Deep Water": Color("#28586e"),
        "Sand": Color("#c7b078"), "Forest": Color("#526d43"), "Hill": Color("#788653")
    }

    func _ready() -> void:
        for key in ["tree_small","tree_medium","tree_large","palm_tree","pine_tree","coconut","bamboo","dead_tree","bush","flower","flower_tree","stone","small_rock","large_rock","rock_hill","green_hill","mountain","mountain_green","bridge","waterfall","stream","pond","town_center","house","barracks","gold","watch_tower","stable","siege_workshop","pagoda","stupa","temple","castle","fortress","stone_wall","gate","rice_paddy","stilt_house"]:
            var path := "res://assets/objects/%s.png" % key
            if ResourceLoader.exists(path):
                object_textures[key] = load(path)
        _build_object_chunks()
        queue_redraw()

    func _build_object_chunks() -> void:
        object_chunks.clear()
        var objects: Array = map_data.get("objects", [])
        for obj in objects:
            var tile_x := int(obj.get("x", 0))
            var tile_y := int(obj.get("y", 0))
            var chunk := Vector2i(floori(float(tile_x) / OBJECT_CHUNK_SIZE), floori(float(tile_y) / OBJECT_CHUNK_SIZE))
            if not object_chunks.has(chunk):
                object_chunks[chunk] = []
            object_chunks[chunk].append(obj)

    func _get_visible_objects(bounds: Vector4i) -> Array:
        var visible_objects: Array = []
        var min_chunk_x := maxi(0, floori(float(bounds.x) / OBJECT_CHUNK_SIZE))
        var max_chunk_x := maxi(0, floori(float(bounds.y) / OBJECT_CHUNK_SIZE))
        var min_chunk_y := maxi(0, floori(float(bounds.z) / OBJECT_CHUNK_SIZE))
        var max_chunk_y := maxi(0, floori(float(bounds.w) / OBJECT_CHUNK_SIZE))
        for chunk_y in range(min_chunk_y, max_chunk_y + 1):
            for chunk_x in range(min_chunk_x, max_chunk_x + 1):
                var chunk := Vector2i(chunk_x, chunk_y)
                if object_chunks.has(chunk):
                    visible_objects.append_array(object_chunks[chunk])
        visible_objects.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
            var a_depth := int(a.get("x", 0)) + int(a.get("y", 0))
            var b_depth := int(b.get("x", 0)) + int(b.get("y", 0))
            if a_depth == b_depth:
                return int(a.get("x", 0)) < int(b.get("x", 0))
            return a_depth < b_depth
        )
        return visible_objects

    func _process(_delta: float) -> void:
        var active_camera := get_viewport().get_camera_2d()
        if active_camera == null:
            return
        var signature := Vector4(active_camera.global_position.x, active_camera.global_position.y, active_camera.zoom.x, active_camera.zoom.y)
        if signature != last_view_signature:
            last_view_signature = signature
            queue_redraw()

    func _visible_tile_bounds(width: int, height: int) -> Vector4i:
        var inverse_transform := get_global_transform_with_canvas().affine_inverse()
        var viewport_size := get_viewport_rect().size
        var corners := [
            inverse_transform * Vector2.ZERO,
            inverse_transform * Vector2(viewport_size.x, 0.0),
            inverse_transform * viewport_size,
            inverse_transform * Vector2(0.0, viewport_size.y)
        ]
        var min_x := INF
        var max_x := -INF
        var min_y := INF
        var max_y := -INF
        for point in corners:
            var tile_x: float = (point.x / (TILE_W * 0.5) + point.y / (TILE_H * 0.5)) * 0.5
            var tile_y: float = (point.y / (TILE_H * 0.5) - point.x / (TILE_W * 0.5)) * 0.5
            min_x = minf(min_x, tile_x)
            max_x = maxf(max_x, tile_x)
            min_y = minf(min_y, tile_y)
            max_y = maxf(max_y, tile_y)
        return Vector4i(maxi(0, floori(min_x) - 3), mini(width - 1, ceili(max_x) + 3), maxi(0, floori(min_y) - 3), mini(height - 1, ceili(max_y) + 3))

    func _tile_color(terrain_name: String, x: int, y: int) -> Color:
        var base: Color = terrain_colors.get(terrain_name, terrain_colors["Grass"])
        var variation := float((x * 17 + y * 31) % 11) * 0.008
        return base.lightened(variation)

    func _iso(x: float, y: float) -> Vector2:
        return Vector2((x - y) * TILE_W * 0.5, (x + y) * TILE_H * 0.5)

    func _draw() -> void:
        var width := int(map_data.get("width", 126))
        var height := int(map_data.get("height", 126))
        var terrain: Dictionary = map_data.get("terrain", {})
        var bounds := _visible_tile_bounds(width, height)
        var min_x := bounds.x
        var max_x := bounds.y
        var min_y := bounds.z
        var max_y := bounds.w
        var half := Vector2(TILE_W * 0.5, TILE_H * 0.5)
        for diagonal in range(min_x + min_y, max_x + max_y + 1):
            var first_x := maxi(min_x, diagonal - max_y)
            var last_x := mini(max_x, diagonal - min_y)
            for x in range(first_x, last_x + 1):
                var y := diagonal - x
                var kind := str(terrain.get("%d,%d" % [x, y], "Grass"))
                var center := _iso(float(x), float(y))
                var points := PackedVector2Array([center + Vector2(0, -half.y), center + Vector2(half.x, 0), center + Vector2(0, half.y), center + Vector2(-half.x, 0)])
                var tile_color := _tile_color(kind, x, y)
                var lit_colors := PackedColorArray([tile_color.lightened(0.12), tile_color.darkened(0.025), tile_color.darkened(0.13), tile_color.lightened(0.055)])
                draw_polygon(points, lit_colors)
                draw_polyline(PackedVector2Array([points[0], points[1], points[2], points[3], points[0]]), Color(0.10, 0.12, 0.08, 0.22), 0.8)
                if kind in ["Water", "Deep Water"] and (x + y) % 3 == 0:
                    draw_line(center + Vector2(-8, 0), center + Vector2(7, 0), Color(0.72, 0.88, 0.87, 0.20), 1.0)
        var visible_objects := _get_visible_objects(Vector4i(min_x - 2, max_x + 2, min_y - 2, max_y + 2))
        for obj in visible_objects:
            var object_x := int(obj.get("x", 0))
            var object_y := int(obj.get("y", 0))
            var object_name := str(obj.get("type", ""))
            var key := object_name.to_lower().replace(" ", "_").replace("(", "").replace(")", "")
            if key == "tree_(small)": key = "tree_small"
            if key == "tree_(medium)": key = "tree_medium"
            if key == "tree_(large)": key = "tree_large"
            var texture: Texture2D = object_textures.get(key)
            if texture == null:
                continue
            var center := _iso(float(obj.get("x", 0)) + 0.5, float(obj.get("y", 0)) + 0.5)
            var draw_size := Vector2(44, 52)
            if "tree" in key or "palm" in key or "pine" in key or "mountain" in key or "hill" in key:
                draw_size = Vector2(66, 84)
            if key == "bridge": draw_size = Vector2(180, 52)
            if key in ["waterfall", "stream"]: draw_size = Vector2(76, 92)
            var object_scale := clampf(float(obj.get("scale", 1.0)), 0.65, 1.35)
            var object_rotation := float(obj.get("rotation", 0.0))
            draw_set_transform(center, object_rotation, Vector2.ONE * object_scale)
            var shadow := PackedVector2Array([Vector2(-draw_size.x * 0.34, 0), Vector2(-draw_size.x * 0.18, -5), Vector2(draw_size.x * 0.18, -5), Vector2(draw_size.x * 0.34, 0), Vector2(draw_size.x * 0.18, 5), Vector2(-draw_size.x * 0.18, 5)])
            draw_colored_polygon(shadow, Color(0.035, 0.045, 0.025, 0.28))
            draw_texture_rect(texture, Rect2(Vector2(-draw_size.x * 0.5, -draw_size.y * 0.82), draw_size), false)
            draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

class BattleBuilding:
    extends Node2D
    var building_name := "Building"
    var texture_key := "town_center"
    var owner_index := 0
    var owner_color := Color("#d93636")
    var tile_position := Vector2i.ZERO
    var hp := 1000
    var max_hp := 1000
    var texture: Texture2D

    func _ready() -> void:
        var path := "res://assets/objects/%s.png" % texture_key
        if ResourceLoader.exists(path):
            texture = load(path)
        queue_redraw()

    func _draw() -> void:
        draw_circle(Vector2(0, 5), 25, Color(0, 0, 0, 0.24))
        if texture:
            var draw_size := Vector2(76, 78)
            if texture_key == "gold": draw_size = Vector2(58, 48)
            if texture_key == "watch_tower": draw_size = Vector2(52, 82)
            draw_texture_rect(texture, Rect2(Vector2(-draw_size.x * 0.5, -draw_size.y * 0.78), draw_size), false)
        else:
            draw_colored_polygon(PackedVector2Array([Vector2(0,-34),Vector2(30,-12),Vector2(0,10),Vector2(-30,-12)]), owner_color)
        draw_rect(Rect2(-22, -48, 44, 5), Color("#21140e"))
        draw_rect(Rect2(-21, -47, 42.0 * float(hp) / float(max_hp), 3), Color("#65c96e"))

class BattleUnit:
    extends Node2D
    var move_target := Vector2.ZERO
    var has_target := false
    var is_selected := false
    var hp := 180
    var max_hp := 180

    func _process(delta: float) -> void:
        if has_target:
            var offset := move_target - position
            if offset.length() < 3.0:
                position = move_target
                has_target = false
            else:
                position += offset.normalized() * minf(UNIT_SPEED * delta, offset.length())
            queue_redraw()

    func _draw() -> void:
        draw_circle(Vector2(0, 5), 13, Color(0,0,0,0.3))
        draw_colored_polygon(PackedVector2Array([Vector2(0,-17),Vector2(10,-3),Vector2(0,10),Vector2(-10,-3)]), Color("#a98a61"))
        draw_circle(Vector2(0,-9), 5, Color("#e8cda4"))
        draw_rect(Rect2(-12,-25,24,4), Color("#21140e"))
        draw_rect(Rect2(-11,-24,22.0 * float(hp) / float(max_hp),2), Color("#68cb6c"))
        if is_selected:
            draw_arc(Vector2(0,5), 17, 0, TAU, 32, Color("#fff0a8"), 2)

func _build_hud() -> void:
    hud_layer = CanvasLayer.new()
    add_child(hud_layer)
    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    hud_layer.add_child(root)
    var top := PanelContainer.new()
    top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    top.offset_bottom = 52
    top.add_theme_stylebox_override("panel", _panel_style())
    root.add_child(top)
    var row := HBoxContainer.new()
    top.add_child(row)
    var title := Label.new()
    title.text = "♛ BURMA: LAST KINGS"
    title.add_theme_color_override("font_color", GOLD)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(title)
    var test_label := Label.new()
    test_label.text = "MAP VISUAL TEST"
    test_label.add_theme_color_override("font_color", CREAM)
    row.add_child(test_label)
    _button(row, "Ⅱ MENU", _open_pause_menu, 84)

    var bottom := PanelContainer.new()
    bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    bottom.offset_top = -76
    bottom.add_theme_stylebox_override("panel", _panel_style())
    root.add_child(bottom)
    var bottom_row := HBoxContainer.new()
    bottom.add_child(bottom_row)
    var map_name := Label.new()
    map_name.text = str(map_data.get("name", settings.get("map_name", "River Crown Valley")))
    map_name.add_theme_color_override("font_color", GOLD)
    map_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    bottom_row.add_child(map_name)
    _button(bottom_row, "−", func(): _change_zoom(1.0 / 1.2), 38)
    _button(bottom_row, "+", func(): _change_zoom(1.2), 38)
    _button(bottom_row, "CENTER", _center_camera, 72)

    status_label = Label.new()
    status_label.text = "MAP DETAIL TEST  •  Drag to pan  •  Pinch with 2 fingers to zoom"
    status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    status_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
    status_label.offset_left = 10
    status_label.offset_bottom = -80
    status_label.add_theme_color_override("font_color", CREAM)
    status_label.add_theme_font_size_override("font_size", 11)
    root.add_child(status_label)

func _build_build_panel(root: Control) -> void:
    build_panel = PanelContainer.new()
    build_panel.visible = false
    build_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
    build_panel.offset_left = -210
    build_panel.offset_top = -250
    build_panel.offset_right = -8
    build_panel.offset_bottom = -82
    build_panel.add_theme_stylebox_override("panel", _panel_style())
    root.add_child(build_panel)
    var list := VBoxContainer.new()
    build_panel.add_child(list)
    var heading := Label.new()
    heading.text = "BUILD STRUCTURE"
    heading.add_theme_color_override("font_color", GOLD)
    list.add_child(heading)
    for building_key in BUILDINGS:
        var data: Dictionary = BUILDINGS[building_key]
        _button(list, "%s  •  %s G" % [building_key, _format_gold(int(data.cost))], func(): _choose_building(building_key), 180)

func _toggle_build_panel() -> void:
    build_panel.visible = not build_panel.visible
    if build_panel.visible:
        _set_status("Choose a structure, then tap a clear land tile.")

func _choose_building(building_name: String) -> void:
    build_mode = building_name
    build_panel.visible = false
    _set_status("Place %s: tap an open land tile. Tap BUILD to cancel." % building_name)

func _panel_style() -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = Color("#21140e", 0.96)
    style.border_color = Color("#9b6b32")
    style.set_border_width_all(1)
    style.set_corner_radius_all(6)
    style.content_margin_left = 8
    style.content_margin_right = 8
    style.content_margin_top = 5
    style.content_margin_bottom = 5
    return style

func _button(parent: Node, label: String, callback: Callable, width: float = 0) -> Button:
    var button := Button.new()
    button.text = label
    button.custom_minimum_size = Vector2(width, 34)
    button.add_theme_font_size_override("font_size", 10)
    button.pressed.connect(callback)
    parent.add_child(button)
    return button

func _update_hud() -> void:
    if is_instance_valid(gold_label):
        gold_label.text = "GOLD %s" % _format_gold(gold)
    if is_instance_valid(units_label):
        units_label.text = "UNITS %d / 180" % units_layer.get_child_count()

func _format_gold(value: int) -> String:
    var raw := str(value)
    var result := ""
    while raw.length() > 3:
        result = "," + raw.substr(raw.length() - 3, 3) + result
        raw = raw.substr(0, raw.length() - 3)
    return raw + result

func _set_status(message: String) -> void:
    if is_instance_valid(status_label):
        status_label.text = message

func _screen_to_world(screen_position: Vector2) -> Vector2:
    return get_canvas_transform().affine_inverse() * screen_position

func _handle_tap(screen_position: Vector2) -> void:
    var world := _screen_to_world(screen_position)
    if not build_mode.is_empty():
        _place_building(world)
        return
    var tapped_unit: BattleUnit
    var tapped_building: BattleBuilding
    var closest := 28.0
    for child in units_layer.get_children():
        var unit := child as BattleUnit
        var distance := unit.position.distance_to(world)
        if distance < closest:
            closest = distance
            tapped_unit = unit
            tapped_building = null
    for child in buildings_layer.get_children():
        var building := child as BattleBuilding
        var distance := building.position.distance_to(world)
        if distance < 34.0 and distance < closest + 8.0:
            tapped_building = building
            tapped_unit = null
            closest = distance
    var previously_selected_unit := selected_unit
    _clear_selection()
    if tapped_unit != null:
        selected_unit = tapped_unit
        selected_unit.is_selected = true
        selected_unit.queue_redraw()
        selection_label.text = "Swordsman  •  HP %d / %d  •  Player Unit" % [selected_unit.hp, selected_unit.max_hp]
        _set_status("Unit selected. Tap a walkable tile to move.")
    elif tapped_building != null:
        selected_building = tapped_building
        selection_label.text = "%s  •  HP %d / %d" % [selected_building.building_name, selected_building.hp, selected_building.max_hp]
        _set_status("Building selected.")
    elif previously_selected_unit != null:
        selected_unit = previously_selected_unit
        selected_unit.move_target = world
        selected_unit.has_target = true
        selected_unit.is_selected = true
        selected_unit.queue_redraw()
        selection_label.text = "Swordsman  •  Moving"
        _set_status("Unit moving to destination.")
    else:
        selection_label.text = "No unit or building selected."

func _clear_selection() -> void:
    if is_instance_valid(selected_unit):
        selected_unit.is_selected = false
        selected_unit.queue_redraw()
    selected_unit = null
    selected_building = null

func _place_building(world: Vector2) -> void:
    var x := int(round((world.x / (TILE_W * 0.5) + world.y / (TILE_H * 0.5)) * 0.5))
    var y := int(round((world.y / (TILE_H * 0.5) - world.x / (TILE_W * 0.5)) * 0.5))
    var width := int(map_data.get("width", 126))
    var height := int(map_data.get("height", 126))
    if x < 0 or y < 0 or x >= width or y >= height:
        _set_status("Outside map boundary.")
        return
    var terrain: Dictionary = map_data.get("terrain", {})
    var kind := str(terrain.get("%d,%d" % [x, y], "Grass"))
    if kind in ["Water", "Deep Water"]:
        _set_status("Cannot build on water.")
        return
    for child in buildings_layer.get_children():
        var existing := child as BattleBuilding
        if existing.tile_position.distance_to(Vector2i(x, y)) < 2.0:
            _set_status("That building site is occupied.")
            return
    var data: Dictionary = BUILDINGS[build_mode]
    var texture_key := str(data.texture)
    _add_building(build_mode, texture_key, Vector2i(x, y), PLAYER_COLORS[0], 0, int(data.cost), true)
    build_mode = ""
    _set_status("Construction placed. (Prototype: instant placement)")
    _update_hud()

func _change_zoom(factor: float) -> void:
    zoom_value = clampf(zoom_value * factor, ZOOM_MIN, ZOOM_MAX)
    camera.zoom = Vector2.ONE * zoom_value

func _zoom_at_screen(screen_position: Vector2, factor: float) -> void:
    var world_before := _screen_to_world(screen_position)
    zoom_value = clampf(zoom_value * factor, ZOOM_MIN, ZOOM_MAX)
    camera.zoom = Vector2.ONE * zoom_value
    var viewport_center := get_viewport_rect().size * 0.5
    camera.position = world_before - (screen_position - viewport_center) / zoom_value

func _center_camera() -> void:
    _center_on_player()

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_LEFT:
            if event.pressed:
                mouse_down = true
                mouse_start = event.position
            else:
                if mouse_down and mouse_start.distance_to(event.position) < 10.0:
                    _handle_tap(event.position)
                mouse_down = false
        elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
            _zoom_at_screen(event.position, 1.12)
        elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
            _zoom_at_screen(event.position, 1.0 / 1.12)
    elif event is InputEventMouseMotion and mouse_down:
        camera.position -= event.relative / zoom_value
    elif event is InputEventScreenTouch:
        if event.pressed:
            touch_points[event.index] = event.position
            if touch_points.size() == 1:
                touch_start = event.position
                touch_moved = false
            elif touch_points.size() == 2:
                touch_moved = true
                var points: Array = touch_points.values()
                pinch_distance = points[0].distance_to(points[1])
        else:
            if touch_points.has(event.index) and touch_points.size() == 1 and not touch_moved and touch_start.distance_to(event.position) < 14.0:
                _handle_tap(event.position)
            touch_points.erase(event.index)
            if touch_points.size() < 2:
                pinch_distance = 0.0
    elif event is InputEventScreenDrag:
        if not touch_points.has(event.index):
            return
        var previous: Vector2 = touch_points[event.index]
        touch_points[event.index] = event.position
        if touch_points.size() >= 2:
            var points: Array = touch_points.values()
            var midpoint: Vector2 = (points[0] + points[1]) * 0.5
            var distance: float = points[0].distance_to(points[1])
            if pinch_distance > 0.0 and distance > 0.0:
                _zoom_at_screen(midpoint, distance / pinch_distance)
            pinch_distance = distance
        else:
            if touch_start.distance_to(event.position) > 12.0:
                touch_moved = true
                camera.position -= (event.position - previous) / zoom_value

func _open_pause_menu() -> void:
    var dialog := ConfirmationDialog.new()
    dialog.title = "PAUSE MENU"
    dialog.dialog_text = "Return to Skirmish Setup?"
    dialog.ok_button_text = "RETURN"
    dialog.cancel_button_text = "CONTINUE"
    dialog.confirmed.connect(func(): get_tree().change_scene_to_file("res://scenes/skirmish.tscn"))
    hud_layer.add_child(dialog)
    dialog.popup_centered()
