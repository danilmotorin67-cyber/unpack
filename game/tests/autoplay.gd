# Автоплейтест: через главное меню начинает игру и проходит все уровни настоящими
# событиями мыши, делает скриншоты. Заодно проверяет поворот правой кнопкой,
# стопки, сохранение/восстановление расстановки и меню паузы.
# Цели для предметов подбирает через логику игры (_free_pos), поэтому заодно
# проверяет, что на каждом уровне всё помещается. Первую вещь уровня кладёт
# не туда — проверяет подсветку ошибки.
# Запуск (нужен дисплей, например xvfb-run):
#   godot --path game res://tests/autoplay.tscn -- <папка_для_скриншотов>
extends Node

const SCALE := 2.0  # окно 1280×720 при вьюпорте 640×360

var main: Node
var out_dir := "user://"
var failed := false
var first_level := 0
var stacked := 0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	main = load("res://scenes/main.tscn").instantiate()
	main.save_path = "user://autotest_save.json"
	var sp := ProjectSettings.globalize_path(main.save_path)
	if FileAccess.file_exists(main.save_path):
		DirAccess.remove_absolute(sp)
	add_child(main)
	await wait(1.0)
	if main.menu == null:
		fail("нет главного меню")
		get_tree().quit(1)
		return
	await snap("0_menu")
	await click(main.menu.button_center("new"))
	await wait(0.3)
	if main.menu != null:
		fail("меню не закрылось после «Новая игра»")
		get_tree().quit(1)
		return
	var first := 0
	await skip_intro()
	if args.size() > 1:
		first = int(args[1]) - 1  # второй аргумент — с какого уровня начать (с 1)
		main.start_level(first)
	first_level = first
	for level in range(first, main.LEVELS.size()):
		await play_level(level)
		if failed:
			get_tree().quit(1)
			return
	# финальный монолог после последней комнаты
	await skip_intro("6_outro", 2.0)
	if main.banner == null or not is_instance_valid(main.banner):
		fail("нет итогового экрана после финального монолога")
	else:
		await wait(0.8)
		await snap("6_final")
		print("outro OK")
	await check_pause_menu()
	if failed:
		get_tree().quit(1)
		return
	print("stacks: %d" % stacked)
	print("ALL OK")
	get_tree().quit()


# Esc открывает паузу, «Продолжить» закрывает.
func check_pause_menu() -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.pressed = true
	Input.parse_input_event(e)
	await wait(0.3)
	if main.menu == null or not main.menu.in_game:
		return fail("Esc не открыл паузу")
	await snap("9_pause")
	await click(main.menu.button_center("settings"))
	await wait(0.2)
	await snap("9_settings")
	await click(main.menu.button_center("back"))
	await wait(0.2)
	await click(main.menu.button_center("resume"))
	await wait(0.2)
	if main.menu != null:
		return fail("пауза не закрылась")
	print("pause menu OK")


# Правая кнопка по поставленной вещи поворачивает её (если она помещается).
func check_rotate(it) -> void:
	var before: int = it.rot
	var p := find_opaque(it)
	await move(p)
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_RIGHT
	e.pressed = true
	e.position = p * SCALE
	e.global_position = e.position
	Input.parse_input_event(e)
	await wait(0.1)
	var up := e.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	await wait(0.2)
	if it.rot == before:
		print("   rotate: %s не повернулся (нет места) — допустимо" % it.id)
	else:
		print("   rotate: %s %d -> %d" % [it.id, before, it.rot])
	if it.state != Item.State.PLACED:
		fail("после поворота вещь не стоит: " + it.id)


# Сохранение посреди комнаты: перезагрузить уровень и сравнить расстановку.
func check_save_restore() -> void:
	var snap_before := {}
	for it in main.items:
		if it.state == Item.State.PLACED:
			snap_before[it.id] = [it.zone["id"], it.zpos, it.rot]
	main._save_state()
	main.load_level(main.level_index, true)
	await wait(0.3)
	for id in snap_before:
		var it = main._find_item(id)
		if it.state != Item.State.PLACED:
			return fail("после загрузки не на месте: " + id)
		var b: Array = snap_before[id]
		if it.zone["id"] != b[0] or it.zpos.distance_to(b[1]) > 0.01 or it.rot != b[2]:
			return fail("после загрузки иначе: %s %s -> %s %s %d" % [id, b, it.zone["id"], it.zpos, it.rot])
	print("save/restore OK (%d вещей)" % snap_before.size())


# Приветственный диалог: снимок и пролистывание кликами.
func skip_intro(prefix := "0_intro", first_wait := 1.2) -> void:
	await wait(first_wait)
	if main.dialog == null:
		return
	var shot := 0
	while main.dialog != null:
		await wait(0.9)
		if main.dialog == null:
			break
		await snap("%s_%d" % [prefix, shot])
		shot += 1
		await click(Vector2(400, 300))
		await click(Vector2(400, 300))
		if shot > 12:
			return fail("диалог не закрывается")
	await wait(0.5)


func fail(msg: String) -> void:
	print("FAIL: ", msg)
	failed = true


func play_level(level: int) -> void:
	await wait(2.4)
	var name: String = main.data["room"]
	if main.level_index != level:
		return fail("ожидался уровень %d, а сейчас %d" % [level, main.level_index])
	await snap("%d_%s_1_start" % [level + 1, name])
	for id in main.containers:
		var s: Sprite2D = main.containers[id]["sprite"]
		await click(find_opaque_rect(s))
		await wait(0.2)
		if not main.containers[id]["open"]:
			return fail("не открылся контейнер " + id)
	var wrong_item = null
	var shot_item := true
	var placed_count := 0
	for box_i in main.boxes.size():
		var box = main.boxes[box_i]
		var bp := Iso.to_screen(box.wpos + Vector3(0, 0, 6))
		await click(bp)
		await wait(0.3)
		while not box.contents.is_empty():
			await click(bp)
			await wait(0.35)
			if shot_item:
				await snap("%d_%s_2_item" % [level + 1, name])
				shot_item = false
			var it = box.loose_item
			if it == null:
				return fail("нет предмета над коробкой")
			var target = null
			print("   take ", it.id)
			# «не туда» кладём последнюю обычную (не настенную) вещь уровня:
			# после неё ставятся только картины, а они висят позади и не загородят её
			var last_item: bool = box_i == main.boxes.size() - 1 and not it.is_wall
			for rest_id in box.contents:
				if not main._find_item(rest_id).is_wall:
					last_item = false
			if wrong_item == null and last_item:
				target = find_target(it, false)
				if target != null:
					wrong_item = it
					print("   wrong ", it.id, " -> ", target)
			if target == null:
				target = find_target(it, true)
			if target == null:
				for o in main.items:
					if o.state == Item.State.PLACED:
						print("   placed ", o.id, " ", o.zone["id"], " ", o.wpos, " foot ", o.foot)
				print("   item foot ", it.foot, " h ", it.height, " allowed ", it.allowed)
				return fail("некуда поставить " + it.id)
			await drag(it, Iso.to_screen(target))
			if it.state == Item.State.PLACED and it.wpos.distance_to(target) > 2.5:
				print("   TARGET ", it.id, " хотели ", target, " встал ", it.zone["id"], " ", it.wpos)
			if it.state != Item.State.PLACED:
				return fail("не встал %s (цель %s)" % [it.id, target])
			placed_count += 1
			if level == first_level and placed_count == 4:
				await check_rotate(it)
				await check_save_restore()
				if failed:
					return
				# после перезагрузки уровня — новые объекты
				box = main.boxes[box_i]
				bp = Iso.to_screen(box.wpos + Vector3(0, 0, 6))
		await click(bp)  # убрать пустую коробку
		await wait(0.3)
	await wait(0.3)
	if wrong_item == null:
		return fail("не нашлось неправильного места для проверки")
	if not main.showing_wrong:
		return fail("не показана подсветка ошибки")
	await snap("%d_%s_3_wrong" % [level + 1, name])
	var fix = find_target(wrong_item, true)
	await drag(wrong_item, Iso.to_screen(fix))
	await wait(1.2)
	if not main.level_done:
		var bad := []
		for it in main.items:
			if it.is_misplaced():
				bad.append("%s@%s" % [it.id, it.zone.get("id", "?")])
		return fail("уровень не пройден, не на месте: %s" % [bad])
	await snap("%d_%s_4_done" % [level + 1, name])
	for it in main.items:
		print("  ", it.id, " -> ", it.zone.get("id", "?"), " ", it.wpos)
	print("level %d (%s) OK" % [level + 1, name])
	if level < main.LEVELS.size() - 1:
		await click(Vector2(320, 300))  # «нажми, чтобы продолжить»
		await wait(0.2)


# Свободное место на подходящей (correct=true) или неподходящей поверхности.
func find_target(it, correct: bool):
	# если есть такая же вещь (группа стопки) на подходящем месте — ставим сверху
	if correct and it.stack != "":
		for base in main.items:
			if base == it or base.stack != it.stack or base.state != Item.State.PLACED or main._hidden_in_container(base):
				continue
			if not it.allowed.has(base.zone.get("tag", "")):
				continue
			var sz: Dictionary = main._stack_zone(base)
			if it.height > sz["max_h"]:
				continue
			var p = main._free_pos(it, sz, main.zone_area(sz).get_center())
			if p != null:
				stacked += 1
				print("   stack: %s на %s" % [it.id, base.id])
				return main.zone_to_world(sz, p)
	for z in main.zones:
		if main.containers.has(z.get("container", "")) and not main.containers[z["container"]]["open"]:
			continue
		if main.is_wall_zone(z) != it.is_wall:
			continue
		if it.allowed.has(z["tag"]) != correct or (not it.is_wall and it.height > z["max_h"]):
			continue
		var area: Rect2 = main.zone_area(z)
		for fx in [0.25, 0.75, 0.5]:
			for fy in [0.25, 0.75, 0.5]:
				var c := area.position + area.size * Vector2(fx, fy)
				var p = main._free_pos(it, z, c)
				if p != null:
					return main.zone_to_world(z, p)
	return null


func drag(it, target_screen: Vector2) -> void:
	var grab := find_opaque(it)
	var off: Vector2 = it.position - grab
	await press(grab, true)
	var to := target_screen - off
	for i in range(1, 7):
		await move(grab.lerp(to, i / 6.0))
	await press(to, false)
	await wait(0.25)


# Видимый пиксель предмета, по которому клик попадёт именно в него
# (а не в вещь, стоящую перед ним). Сначала ищем у центра, потом по всему спрайту.
func find_opaque(it) -> Vector2:
	var c: Vector2 = it.position + Vector2(0, -3)
	var rect := Rect2(it.position + it.offset, it.texture.get_size())
	var best := c
	var best_d := INF
	for y in range(int(rect.position.y), int(rect.end.y)):
		for x in range(int(rect.position.x), int(rect.end.x)):
			var p := Vector2(x, y) + Vector2(0.5, 0.5)
			if it.hit(p) and main._object_at(p.floor()) == it:
				var d := p.distance_squared_to(c)
				if d < best_d:
					best_d = d
					best = p
	if best_d == INF:
		print("   WARN: ", it.id, " полностью закрыт другими вещами")
	return best


func find_opaque_rect(s: Sprite2D) -> Vector2:
	var size := s.texture.get_size()
	return (s.position + size / 2).floor() + Vector2(0.5, 0.5)


func move(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p * SCALE
	e.global_position = e.position
	Input.warp_mouse(e.position)
	Input.parse_input_event(e)
	await wait(0.02)


func press(p: Vector2, down: bool) -> void:
	await move(p)
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = p * SCALE
	e.global_position = e.position
	Input.parse_input_event(e)
	await wait(0.03)


func click(p: Vector2) -> void:
	await press(p, true)
	await press(p, false)


func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join("%s.png" % name))
