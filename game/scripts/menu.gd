# Меню: главное (при запуске), пауза (Esc в игре), выбор комнаты, настройки.
# Кнопки — пиксельный текст; щелчок отдаёт действие через сигнал action.
class_name Menu
extends Node2D

signal action(name: String, arg: Variant)

const DIR := "res://assets/portrait/"
const C_TEXT := Color("2e2430")
const C_HOVER := Color("c8664f")
const C_OFF := Color("cdb995")
const VIEW := Vector2(640, 360)

var screen := "main"
var has_progress := false
var max_level := 0
var room_names: Array = []
var settings := {}
var in_game := false          # пауза поверх игры, а не главное меню
var _buttons: Array = []      # {id, arg, rect, text: PixelText, enabled}
var _hover := -1
var _confirm_new := false
var sfx: Sfx


func show_screen(name: String) -> void:
	screen = name
	_confirm_new = false
	_rebuild()


func _rebuild() -> void:
	for c in get_children():
		c.queue_free()
	_buttons.clear()
	_hover = -1
	# затемнение: полупрозрачная полоса цвета контура поверх комнаты
	var dim := ColorRect.new()
	dim.color = Color(0.18, 0.14, 0.19, 0.35)
	dim.size = VIEW
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	match screen:
		"main", "pause":
			_main_screen()
		"rooms":
			_rooms_screen()
		"settings":
			_settings_screen()


func _panel(r: Rect2) -> void:
	var n := NinePatchRect.new()
	n.texture = load(DIR + "frame.png")
	n.patch_margin_left = 4
	n.patch_margin_top = 4
	n.patch_margin_right = 4
	n.patch_margin_bottom = 4
	n.position = r.position
	n.size = r.size
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(n)


func _label(text: String, pos: Vector2, scale_k := 2, color := C_TEXT, centered := true) -> PixelText:
	var t := PixelText.new()
	t.text = text
	t.scale = Vector2(scale_k, scale_k)
	t.position = pos
	t.color = color
	t.shadow = false
	t.centered = centered
	add_child(t)
	return t


func _button(id: String, text: String, pos: Vector2, enabled := true, arg: Variant = null) -> void:
	var t := _label(text, pos, 2, C_TEXT if enabled else C_OFF)
	var w := t.text_width() * 2
	var rect := Rect2(pos.x - w / 2.0 - 6, pos.y - 3, w + 12, 20)
	_buttons.append({"id": id, "arg": arg, "rect": rect, "text": t, "enabled": enabled})


func _main_screen() -> void:
	var top := 70.0
	_panel(Rect2(190, top - 10, 260, 214 if not in_game else 186))
	if not in_game:
		_label("РАСПАКОВКА", Vector2(320, top + 6), 3)
		_label("ДЛЯ КАТИ", Vector2(320, top + 32), 1, Color("9a4639"))
		top += 56
	else:
		_label("ПАУЗА", Vector2(320, top + 6), 3)
		top += 40
	var items: Array = []
	if in_game:
		items = [["resume", "ПРОДОЛЖИТЬ", true], ["rooms", "КОМНАТЫ", true], ["settings", "НАСТРОЙКИ", true], ["to_main", "ГЛАВНОЕ МЕНЮ", true], ["quit", "ВЫХОД", true]]
	else:
		items = [["continue", "ПРОДОЛЖИТЬ", has_progress],
			["new", "НАЧАТЬ ЗАНОВО?" if _confirm_new else "НОВАЯ ИГРА", true],
			["rooms", "КОМНАТЫ", has_progress], ["settings", "НАСТРОЙКИ", true], ["quit", "ВЫХОД", true]]
	for i in items.size():
		_button(items[i][0], items[i][1], Vector2(320, top + i * 26), items[i][2])
	if _confirm_new:
		_label("ПРОГРЕСС СОТРЁТСЯ. НАЖМИ ЕЩЁ РАЗ", Vector2(320, top + items.size() * 26 + 2), 1, Color("9a4639"))


func _rooms_screen() -> void:
	var top := 64.0
	_panel(Rect2(190, top - 10, 260, 60 + room_names.size() * 26 + 30))
	_label("КОМНАТЫ", Vector2(320, top + 4), 2)
	top += 34
	for i in room_names.size():
		var open := i <= max_level
		_button("room", "%d. %s" % [i + 1, room_names[i]] if open else "%d. ? ? ?" % [i + 1], Vector2(320, top + i * 26), open, i)
	_button("back", "НАЗАД", Vector2(320, top + room_names.size() * 26 + 8))


func _settings_screen() -> void:
	var top := 84.0
	_panel(Rect2(170, top - 14, 300, 190))
	_label("НАСТРОЙКИ", Vector2(320, top), 2)
	top += 34
	var rows := [["music", "МУЗЫКА"], ["sfx", "ЗВУКИ"]]
	for i in rows.size():
		var y := top + i * 28
		_label(rows[i][1], Vector2(196, y), 2, C_TEXT, false)
		_button("vol_down", "-", Vector2(352, y), true, rows[i][0])
		_label(str(int(round(settings[rows[i][0]] * 10))), Vector2(384, y), 2)
		_button("vol_up", "+", Vector2(416, y), true, rows[i][0])
	var fy := top + 2 * 28
	_label("ЭКРАН", Vector2(196, fy), 2, C_TEXT, false)
	_button("fullscreen", "ВЕСЬ" if settings["fullscreen"] else "ОКНО", Vector2(384, fy))
	_button("back", "НАЗАД", Vector2(320, fy + 40))


# ------------------------------------------------------------------ ввод

func hover(mp: Vector2) -> void:
	var h := -1
	for i in _buttons.size():
		if _buttons[i]["enabled"] and _buttons[i]["rect"].has_point(mp):
			h = i
	if h != _hover:
		if _hover >= 0 and _hover < _buttons.size():
			_buttons[_hover]["text"].color = C_TEXT
		_hover = h
		if h >= 0:
			_buttons[h]["text"].color = C_HOVER
	return


func hovering() -> bool:
	return _hover >= 0


func click(mp: Vector2) -> void:
	hover(mp)
	if _hover < 0:
		return
	var b: Dictionary = _buttons[_hover]
	if sfx:
		sfx.play("pick", -4.0)
	match b["id"]:
		"new":
			if has_progress and not _confirm_new:
				_confirm_new = true
				_rebuild()
				return
			action.emit("new", null)
		"rooms":
			show_screen("rooms")
		"settings":
			show_screen("settings")
		"back":
			show_screen("pause" if in_game else "main")
		"vol_down", "vol_up":
			var k: String = b["arg"]
			settings[k] = clampf(snappedf(settings[k] + (0.1 if b["id"] == "vol_up" else -0.1), 0.1), 0.0, 1.0)
			action.emit("settings", settings)
			_rebuild()
		"fullscreen":
			settings["fullscreen"] = not settings["fullscreen"]
			action.emit("settings", settings)
			_rebuild()
		_:
			action.emit(b["id"], b["arg"])


func back() -> void:
	if screen in ["rooms", "settings"]:
		show_screen("pause" if in_game else "main")
	elif in_game:
		action.emit("resume", null)


# Центр кнопки (для автотеста).
func button_center(id: String, arg: Variant = null) -> Vector2:
	for b in _buttons:
		if b["id"] == id and (arg == null or b["arg"] == arg):
			return b["rect"].get_center()
	return Vector2(-1, -1)
