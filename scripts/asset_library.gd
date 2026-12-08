extends Node
## Central, lazy-loading texture cache shared by map tools and runtime scenes.
## Textures remain cached while referenced by this autoload.

const OBJECTS_DIR := "res://assets/objects/"
const MIN_OBJECT_TEXTURE_SIZE := 8
var _texture_cache: Dictionary = {}

func get_texture(path: String) -> Texture2D:
    if path.is_empty() or not ResourceLoader.exists(path):
        return null
    if _texture_cache.has(path):
        return _texture_cache[path] as Texture2D

    var texture := ResourceLoader.load(path) as Texture2D
    if texture == null:
        return null

    _texture_cache[path] = texture
    return texture

func get_object_texture(object_key: String) -> Texture2D:
    if object_key.is_empty():
        return null

    var path := OBJECTS_DIR + object_key + ".png"
    var texture := get_texture(path)
    if texture == null:
        return null

    # A number of legacy object files are tiny placeholder PNGs (under 8 px).
    # Do not stretch those across a map tile; let MapCanvas draw its clear
    # vector fallback until proper HD art replaces the placeholder.
    if texture.get_width() < MIN_OBJECT_TEXTURE_SIZE or texture.get_height() < MIN_OBJECT_TEXTURE_SIZE:
        return null

    return texture

func clear_cache() -> void:
    _texture_cache.clear()

func get_cached_texture_count() -> int:
    return _texture_cache.size()
