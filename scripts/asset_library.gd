extends Node
## Central, lazy-loading texture cache shared by map tools and runtime scenes.
## Textures remain cached while referenced by this autoload.

const OBJECTS_DIR := "res://assets/objects/"
var _texture_cache: Dictionary = {}

func get_texture(path: String) -> Texture2D:
    if path.is_empty() or not ResourceLoader.exists(path):
        return null
    if _texture_cache.has(path):
        return _texture_cache[path] as Texture2D
    var texture := ResourceLoader.load(path) as Texture2D
    if texture != null:
        _texture_cache[path] = texture
    return texture

func get_object_texture(object_key: String) -> Texture2D:
    if object_key.is_empty():
        return null
    var path := OBJECTS_DIR + object_key + ".png"
    return get_texture(path)

func clear_cache() -> void:
    _texture_cache.clear()

func get_cached_texture_count() -> int:
    return _texture_cache.size()
