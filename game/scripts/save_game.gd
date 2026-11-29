# Сохранение: настройки, прогресс и расстановка текущей комнаты.
# Файл — user://save.json (в Windows: %APPDATA%/Godot/app_userdata/Распаковка).
class_name SaveGame
extends RefCounted

var path := "user://save.json"
var data := {}


func _init(p := "user://save.json") -> void:
	path = p
	data = defaults()
	load_file()


static func defaults() -> Dictionary:
	return {
		"version": 1,
		"settings": {"music": 0.7, "sfx": 0.8, "fullscreen": true},
		"intro_done": false,
		"max_level": 0,      # самая дальняя открытая комната
		"level": 0,          # комната, на которой остановились
		"room_state": {},    # расстановка этой комнаты (пусто — начать с коробок)
		"has_progress": false,
	}


func load_file() -> void:
	if not FileAccess.file_exists(path):
		return
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		var d := defaults()
		for k in parsed:
			d[k] = parsed[k]
		for k in defaults()["settings"]:
			if not d["settings"].has(k):
				d["settings"][k] = defaults()["settings"][k]
		data = d


func save_file() -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))


func reset_progress() -> void:
	var settings: Dictionary = data["settings"]
	data = defaults()
	data["settings"] = settings
	save_file()


func remove() -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
