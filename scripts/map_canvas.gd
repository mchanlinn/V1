extends Control
signal changed
signal edit_started
signal cursor_info(text: String)

const TILE_DEFAULT := 16.0
const SPAWN_COLORS := [Color("#d94a36"), Color("#347bd5"), Color("#4ca65a"), Color("#e4c044"), Color("#9a62c9"), Color("#e18c35"), Color("#42b9b0"), Color("#d56d9a")]

var map_data: Dictionary = {}
var zoom := 0.65
var pan := Vector2(18, 18)
var active_tool := "Hand"
var active_terrain := "Grass"
var active_object := "Tree (Small)"
var active_spawn_index := 0
var show_grid := true
var show_collision_preview := false
var brush_radius := 1
var smart_brush := true
var panning := false
var last_mouse := Vector2.ZERO
var touch_points: Dictionary = {}
var pinch_distance := 0.0
var selected_object_index := -1
var gesture_edit_started := false
var touch_start_position := Vector2.ZERO
var touch_moved := false
var touch_used_multitouch := false
var object_textures: Dictionary = {}
static var shared_object_textures: Dictionary = {}
var layer_visibility := {"Base Terrain":true,"Nature":true,"Structures":true,"Units / Markers":true,"Player Spawns":true}

func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP
    if shared_object_textures.is_empty():
        var dir := DirAccess.open("res://assets/objects")
        if dir:
            for sprite_file in dir.get_files():
                if sprite_file.get_extension().to_lower() in ["png", "webp"]:
                    var texture_path := "res://assets/objects/" + sprite_file
                    var texture := ResourceLoader.load(texture_path) as Texture2D
                    if texture != null:
                        shared_object_textures[sprite_file.get_basename()] = texture
    object_textures = shared_object_textures
    queue_redraw()

func _map_width() -> int:
    return maxi(1, int(map_data.get("width", 82)))

func _map_height() -> int:
    return maxi(1, int(map_data.get("height", 82)))

func _tile_size() -> float:
    return float(map_data.get("tile_size", TILE_DEFAULT))

func _draw() -> void:
    draw_rect(Rect2(Vector2.ZERO, size), Color("#17140e"))
    var ts := _tile_size()
    var map_w := _map_width()
    var map_h := _map_height()
    var world_w := map_w * ts
    var world_h := map_h * ts

    # Convert the screen viewport to map-space and clamp it to the map.
    var visible_world := Rect2(-pan / zoom, size / zoom)
    var min_x := clampi(floori(visible_world.position.x / ts), 0, map_w - 1)
    var min_y := clampi(floori(visible_world.position.y / ts), 0, map_h - 1)
    var max_x := clampi(ceili(visible_world.end.x / ts), 0, map_w)
    var max_y := clampi(ceili(visible_world.end.y / ts), 0, map_h)

    draw_set_transform(pan, 0.0, Vector2(zoom, zoom))
    draw_rect(Rect2(0, 0, world_w, world_h), Color("#a5a77c"))

    if bool(layer_visibility.get("Base Terrain", true)):
        var terrain: Dictionary = map_data.get("terrain", {})
        for y in range(min_y, max_y):
            for x in range(min_x, max_x):
                var key := "%d,%d" % [x, y]
                if terrain.has(key):
                    draw_rect(Rect2(x * ts, y * ts, ts, ts), _terrain_color(str(terrain[key])))

    if show_grid:
        var grid_color := Color(0.18, 0.19, 0.12, 0.38)
        for x in range(min_x, max_x + 1):
            var px := x * ts
            draw_line(Vector2(px, min_y * ts), Vector2(px, max_y * ts), grid_color, 0.7)
        for y in range(min_y, max_y + 1):
            var py := y * ts
            draw_line(Vector2(min_x * ts, py), Vector2(max_x * ts, py), grid_color, 0.7)

    var objects: Array = map_data.get("objects", [])
    # Sprites can overhang their tile (bridges, trees), so retain a small safety margin.
    var object_margin := ts * 4.0
    var cull_rect := visible_world.grow(object_margin)
    for i in range(objects.size()):
        var obj: Dictionary = objects[i]
        var type_name := str(obj.get("type", "Object"))
        var layer := _object_layer(type_name)
        if not bool(layer_visibility.get(layer, true)):
            continue
        var tile_position := Vector2(float(obj.get("x", 0)), float(obj.get("y", 0))) * ts
        var center := tile_position + Vector2.ONE * (ts * 0.5)
        if not cull_rect.has_point(center):
            continue
        var key := type_name.to_lower().replace(" ", "_").replace("(", "").replace(")", "")
        var tex: Texture2D = object_textures.get(key)
        var rotation := float(obj.get("rotation", 0.0))
        if tex:
            var draw_size := Vector2(ts * 1.8, ts * 2.0)
            if type_name == "Bridge": draw_size = Vector2(ts * 6.5, ts * 1.8)
            elif type_name == "Waterfall": draw_size = Vector2(ts * 2.0, ts * 2.4)
            draw_set_transform(pan + center * zoom, rotation, Vector2(zoom, zoom))
            draw_texture_rect(tex, Rect2(-draw_size * 0.5, draw_size), false)
            draw_set_transform(pan, 0.0, Vector2(zoom, zoom))
        else:
            draw_circle(center, ts * 0.34, _object_color(type_name))
            draw_arc(center, ts * 0.42, 0, TAU, 24, Color("#2c2113"), 1.5)
        if show_collision_preview and _is_blocking_object(type_name):
            var collision_rect := Rect2(tile_position, Vector2.ONE * ts)
            draw_rect(collision_rect, Color(0.85, 0.16, 0.10, 0.28), true)
            draw_rect(collision_rect, Color("#d94a36"), false, 1.2)
        if i == selected_object_index:
            draw_arc(center, ts * 0.72, 0, TAU, 32, Color("#ffe17a"), 2.2)

    if bool(layer_visibility.get("Player Spawns", true)):
        for spawn in map_data.get("spawns", []):
            var center := Vector2(float(spawn.get("x", 0)) + 0.5, float(spawn.get("y", 0)) + 0.5) * ts
            if not cull_rect.has_point(center):
                continue
            var idx := clampi(int(spawn.get("id", 1)) - 1, 0, 7)
            draw_circle(center, ts * 0.48, SPAWN_COLORS[idx])
            draw_arc(center, ts * 0.62, 0, TAU, 32, Color(1, 0.86, 0.42), 2.5)
            draw_string(ThemeDB.fallback_font, center + Vector2(-4, 5), str(idx + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
    draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _is_blocking_object(type_name: String) -> bool:
    var s := type_name.to_lower()
    if "flower" in s or "bush" in s or s == "stone" or "small rock" in s or "green hill" in s or "bridge" in s or "waterfall" in s: return false
    if "tree" in s or "palm" in s or "pine" in s or "coconut" in s or "bamboo" in s: return true
    if "rock hill" in s or "mountain" in s or "large rock" in s: return true
    return _object_layer(type_name) == "Structures"

func _object_layer(type_name: String) -> String:
    var s := type_name.to_lower()
    if "tree" in s or "palm" in s or "pine" in s or "coconut" in s or "bamboo" in s or "bush" in s or "flower" in s or "stone" in s or "rock" in s or "green hill" in s:
        return "Nature"
    if "infantry" in s or "archer" in s or "cavalry" in s or "elephant" in s or "scout" in s or "monk" in s or "ship" in s or "builder" in s:
        return "Units / Markers"
    return "Structures"

func _gui_input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        if event.pressed:
            touch_points[event.index] = event.position
            if touch_points.size() == 1:
                gesture_edit_started = false
                touch_start_position = event.position
                touch_moved = false
                touch_used_multitouch = false
                if active_tool == "Hand":
                    panning = true
                    last_mouse = event.position
            elif touch_points.size() == 2:
                touch_used_multitouch = true
                panning = false
                var pts: Array = touch_points.values()
                pinch_distance = pts[0].distance_to(pts[1])
            accept_event()
        else:
            touch_points.erase(event.index)
            if touch_points.size() < 2: pinch_distance = 0.0
            if touch_points.is_empty():
                if not touch_moved and not touch_used_multitouch:
                    _handle_tap(touch_start_position)
                panning = false
            accept_event()
    elif event is InputEventScreenDrag:
        touch_points[event.index] = event.position
        if touch_points.size() >= 2:
            touch_used_multitouch = true
            var pts: Array = touch_points.values()
            var midpoint: Vector2 = (pts[0] + pts[1]) * 0.5
            var distance: float = pts[0].distance_to(pts[1])
            if pinch_distance > 0.0 and distance > 0.0: _zoom_at(midpoint, distance / pinch_distance)
            pinch_distance = distance
        elif active_tool == "Hand":
            touch_moved = true
            pan += event.relative
            queue_redraw()
        elif active_tool == "Terrain" or active_tool == "Erase":
            touch_moved = true
            _begin_edit()
            _apply_at(event.position)
        elif active_tool == "Select":
            touch_moved = true
            if selected_object_index < 0: _select_object_at(touch_start_position)
            if selected_object_index >= 0: _move_selected_to(event.position)
        cursor_info.emit(_cursor_text(event.position))
        accept_event()
    elif event is InputEventMouseButton:
        if event.button_index in [MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT]:
            panning = event.pressed
            last_mouse = event.position
            accept_event()
        elif event.button_index == MOUSE_BUTTON_LEFT:
            if event.pressed:
                gesture_edit_started = false
                if active_tool == "Hand":
                    panning = true
                    last_mouse = event.position
                elif active_tool == "Select":
                    _select_object_at(event.position)
                else:
                    _begin_edit()
                    _handle_tap(event.position)
            else:
                panning = false
            accept_event()
        elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
            _zoom_at(event.position, 1.15)
            accept_event()
        elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
            _zoom_at(event.position, 1.0 / 1.15)
            accept_event()
    elif event is InputEventMouseMotion:
        if panning:
            pan += event.position - last_mouse
            last_mouse = event.position
            queue_redraw()
        elif event.button_mask & MOUSE_BUTTON_MASK_LEFT:
            if active_tool == "Terrain" or active_tool == "Erase":
                _begin_edit()
                _apply_at(event.position)
            elif active_tool == "Select" and selected_object_index >= 0:
                _move_selected_to(event.position)
        cursor_info.emit(_cursor_text(event.position))
        accept_event()

func _handle_tap(pos: Vector2) -> void:
    if active_tool == "Select":
        _select_object_at(pos)
    elif active_tool == "Rotate":
        _rotate_object_at(pos)
    elif active_tool == "Duplicate":
        _duplicate_object_at(pos)
    elif active_tool != "Hand":
        _begin_edit()
        _apply_at(pos)

func _begin_edit() -> void:
    if not gesture_edit_started:
        gesture_edit_started = true
        edit_started.emit()

func _select_object_at(pos: Vector2) -> void:
    var tile := _tile_at(pos)
    selected_object_index = -1
    var objects: Array = map_data.get("objects", [])
    for i in range(objects.size() - 1, -1, -1):
        if int(objects[i].get("x", -99)) == tile.x and int(objects[i].get("y", -99)) == tile.y:
            selected_object_index = i
            break
    queue_redraw()

func _move_selected_to(pos: Vector2) -> void:
    if selected_object_index < 0: return
    var tile := _tile_at(pos)
    if not _inside_map(tile): return
    var objects: Array = map_data.get("objects", [])
    if selected_object_index >= objects.size(): return
    if int(objects[selected_object_index].get("x", -1)) == tile.x and int(objects[selected_object_index].get("y", -1)) == tile.y: return
    _begin_edit()
    objects[selected_object_index]["x"] = tile.x
    objects[selected_object_index]["y"] = tile.y
    map_data["objects"] = objects
    queue_redraw()
    changed.emit()

func _rotate_object_at(pos: Vector2) -> void:
    var tile := _tile_at(pos)
    var objects: Array = map_data.get("objects", [])
    for i in range(objects.size() - 1, -1, -1):
        if int(objects[i].get("x", -99)) == tile.x and int(objects[i].get("y", -99)) == tile.y:
            _begin_edit()
            objects[i]["rotation"] = fposmod(float(objects[i].get("rotation", 0.0)) + PI / 2.0, TAU)
            selected_object_index = i
            map_data["objects"] = objects
            queue_redraw()
            changed.emit()
            return

func _duplicate_object_at(pos: Vector2) -> void:
    var tile := _tile_at(pos)
    var objects: Array = map_data.get("objects", [])
    for i in range(objects.size() - 1, -1, -1):
        if int(objects[i].get("x", -99)) == tile.x and int(objects[i].get("y", -99)) == tile.y:
            _begin_edit()
            var copy: Dictionary = objects[i].duplicate(true)
            copy["x"] = mini(tile.x + 1, _map_width() - 1)
            copy["y"] = tile.y
            objects.append(copy)
            selected_object_index = objects.size() - 1
            map_data["objects"] = objects
            queue_redraw()
            changed.emit()
            return

func _cursor_text(pos: Vector2) -> String:
    var tile := _tile_at(pos)
    return "Tile: %d, %d   |   Zoom: %d%%" % [tile.x, tile.y, roundi(zoom * 100)]

func _zoom_at(pos: Vector2, factor: float) -> void:
    var old := zoom
    zoom = clampf(zoom * factor, 0.07, 2.2)
    var world := (pos - pan) / old
    pan = pos - world * zoom
    queue_redraw()

func zoom_by(factor: float) -> void:
    _zoom_at(size * 0.5, factor)

func fit_to_view() -> void:
    var world_w := _map_width() * _tile_size()
    var world_h := _map_height() * _tile_size()
    var fit_x := maxf(0.07, (size.x - 36.0) / world_w)
    var fit_y := maxf(0.07, (size.y - 36.0) / world_h)
    zoom = clampf(minf(fit_x, fit_y), 0.07, 1.5)
    pan = (size - Vector2(world_w, world_h) * zoom) * 0.5
    queue_redraw()

func _tile_at(pos: Vector2) -> Vector2i:
    var world := (pos - pan) / zoom
    var ts := _tile_size()
    return Vector2i(floori(world.x / ts), floori(world.y / ts))

func _inside_map(tile: Vector2i) -> bool:
    return tile.x >= 0 and tile.y >= 0 and tile.x < _map_width() and tile.y < _map_height()

func _apply_at(pos: Vector2) -> void:
    var tile := _tile_at(pos)
    if not _inside_map(tile): return
    if active_tool == "Terrain":
        if not map_data.has("terrain"): map_data["terrain"] = {}
        var changed_tiles: Array[Vector2i] = []
        var start := -floori(float(brush_radius - 1) / 2.0)
        for oy in range(start, start + brush_radius):
            for ox in range(start, start + brush_radius):
                var tx := tile.x + ox
                var ty := tile.y + oy
                if tx >= 0 and ty >= 0 and tx < _map_width() and ty < _map_height():
                    map_data["terrain"]["%d,%d" % [tx, ty]] = active_terrain
                    changed_tiles.append(Vector2i(tx, ty))
        if smart_brush:
            _update_terrain_connections(changed_tiles)
        else:
            _clear_terrain_connections(changed_tiles)
    elif active_tool == "Object":
        if not map_data.has("objects"): map_data["objects"] = []
        map_data["objects"].append({"x":tile.x, "y":tile.y, "type":active_object, "rotation":0.0})
    elif active_tool == "Spawn":
        var spawns: Array = map_data.get("spawns", [])
        var found := -1
        for i in range(spawns.size()):
            if int(spawns[i].get("id", i + 1)) == active_spawn_index + 1:
                found = i
                break
        var item := {"id":active_spawn_index + 1, "x":tile.x, "y":tile.y, "team":"Player %d" % (active_spawn_index + 1)}
        if found >= 0:
            spawns[found] = item
        elif spawns.size() < mini(8, int(map_data.get("spawn_slots", 8))):
            spawns.append(item)
        map_data["spawns"] = spawns
    elif active_tool == "Erase":
        var key := "%d,%d" % [tile.x, tile.y]
        if map_data.has("terrain"): map_data["terrain"].erase(key)
        var objects: Array = map_data.get("objects", [])
        for i in range(objects.size() - 1, -1, -1):
            if int(objects[i].get("x", -1)) == tile.x and int(objects[i].get("y", -1)) == tile.y:
                objects.remove_at(i)
        var spawns: Array = map_data.get("spawns", [])
        for i in range(spawns.size() - 1, -1, -1):
            if int(spawns[i].get("x", -1)) == tile.x and int(spawns[i].get("y", -1)) == tile.y:
                spawns.remove_at(i)
        map_data["objects"] = objects
        map_data["spawns"] = spawns
        if smart_brush:
            _update_terrain_connections([tile])
        else:
            _clear_terrain_connections([tile])
    queue_redraw()
    changed.emit()


func _update_terrain_connections(changed_tiles: Array[Vector2i]) -> void:
    var terrain: Dictionary = map_data.get("terrain", {})
    var connections: Dictionary = map_data.get("terrain_connections", {})
    var affected: Dictionary = {}
    var offsets := [Vector2i.ZERO, Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
    for tile in changed_tiles:
        for offset in offsets:
            var candidate: Vector2i = tile + offset
            if _inside_map(candidate): affected[candidate] = true
    for candidate in affected:
        var key := "%d,%d" % [candidate.x, candidate.y]
        if not terrain.has(key):
            connections.erase(key)
            continue
        var terrain_type := str(terrain[key])
        var mask := 0
        if str(terrain.get("%d,%d" % [candidate.x, candidate.y - 1], "")) == terrain_type: mask = mask | 1
        if str(terrain.get("%d,%d" % [candidate.x + 1, candidate.y], "")) == terrain_type: mask = mask | 2
        if str(terrain.get("%d,%d" % [candidate.x, candidate.y + 1], "")) == terrain_type: mask = mask | 4
        if str(terrain.get("%d,%d" % [candidate.x - 1, candidate.y], "")) == terrain_type: mask = mask | 8
        connections[key] = mask
    map_data["terrain_connections"] = connections


func _clear_terrain_connections(changed_tiles: Array[Vector2i]) -> void:
    var connections: Dictionary = map_data.get("terrain_connections", {})
    var offsets := [Vector2i.ZERO, Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
    for tile in changed_tiles:
        for offset in offsets:
            var candidate: Vector2i = tile + offset
            if _inside_map(candidate):
                connections.erase("%d,%d" % [candidate.x, candidate.y])
    map_data["terrain_connections"] = connections

func _terrain_color(name: String) -> Color:
    match name:
        "Grass": return Color("#a5a77c")
        "Dirt": return Color("#947456")
        "Sand": return Color("#d7c18c")
        "Snow": return Color("#d9dfdf")
        "Desert": return Color("#c8a66d")
        "Rocky", "Rock": return Color("#858277")
        "Hill": return Color("#929b70")
        "Mountain": return Color("#88877d")
        "Forest": return Color("#526c43")
        "Water", "River", "Deep Water", "Shallow Water", "Lake", "Pond": return Color("#5c91a0")
        "Road", "Path": return Color("#b69a72")
        "Swamp", "Marsh": return Color("#74836b")
    return Color("#a5a77c")

func _object_color(name: String) -> Color:
    var s := name.to_lower()
    if "tree" in s or "bamboo" in s or "bush" in s: return Color("#526c43")
    if "house" in s or "temple" in s or "castle" in s or "town" in s: return Color("#d99b32")
    if "wall" in s or "gate" in s or "tower" in s: return Color("#999b91")
    return Color("#d2b75e")

func set_layer_visibility(layer_name: String, enabled: bool) -> void:
    layer_visibility[layer_name] = enabled
    queue_redraw()

func set_map(data: Dictionary) -> void:
    map_data = data
    if not map_data.has("terrain"): map_data["terrain"] = {}
    if not map_data.has("objects"): map_data["objects"] = []
    if not map_data.has("spawns"): map_data["spawns"] = []
    var layers: Dictionary = map_data.get("layers", {})
    for key in layers: layer_visibility[key] = bool(layers[key])
    queue_redraw()
