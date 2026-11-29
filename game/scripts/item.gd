# Предмет, который достают из коробки и ставят на поверхность.
class_name Item
extends PixelSprite

enum State { IN_BOX, LOOSE, DRAGGED, PLACED }

const SHADOW_COLOR := Color(0.18, 0.14, 0.19, 0.32)
const STEAM_FRAMES := [
	preload("res://assets/sprites/steam_0.png"),
	preload("res://assets/sprites/steam_1.png"),
	preload("res://assets/sprites/steam_2.png"),
	preload("res://assets/sprites/steam_3.png"),
]

var id := ""
var allowed: Array = []
var snd := "wood"             # звук, когда вещь ставят
var stack := ""               # группа стопки: на вещь той же группы можно ставить сверху
var foot := Rect2()               # след на поверхности относительно wpos (мировые единицы)
var height := 0.0
var state := State.IN_BOX
var wpos := Vector3.ZERO          # мировая позиция (центр следа, низ)
var zone: Dictionary = {}         # зона, на которой стоит (если PLACED)
var from_box: Node = null         # коробка, над которой висит (если LOOSE)
var home := Vector3.ZERO          # куда вернуть, если отпустили мимо
var home_state := State.LOOSE
var home_zone: Dictionary = {}
var zpos := Vector2.ZERO          # позиция в координатах зоны (см. main.zone_area)
var home_zpos := Vector2.ZERO
var home_rot := 0

# повороты: [текстура, якорь, след] на каждый из 4 поворотов
var rot := 0
var _rots: Array = []

# вещи на стенах: два спрайта — для левой и правой стены
var is_wall := false
var wall_side := "R"
var home_side := "R"
var _wall_tex := {}

var _shadow: Node2D
var _steam: Sprite2D
var steamy := false


func _ready() -> void:
	_shadow = Node2D.new()
	_shadow.show_behind_parent = true
	_shadow.draw.connect(_draw_shadow)
	add_child(_shadow)


func setup_rots(rots: Array) -> void:
	_rots = rots
	set_rot(0)


func can_rotate() -> bool:
	return not is_wall and _rots.size() == 4


func set_rot(r: int) -> void:
	rot = r % 4
	var e: Array = _rots[rot]
	set_tex(e[0], e[1])
	foot = e[2]
	if _shadow:
		_shadow.queue_redraw()


func setup_wall(tex_l: Texture2D, anchor_l: Vector2, tex_r: Texture2D, anchor_r: Vector2) -> void:
	is_wall = true
	_wall_tex = {"L": [tex_l, anchor_l], "R": [tex_r, anchor_r]}
	set_wall_side("R")


func set_wall_side(side: String) -> void:
	wall_side = side
	set_tex(_wall_tex[side][0], _wall_tex[side][1])


func is_misplaced() -> bool:
	return state == State.PLACED and not allowed.has(zone.get("tag", ""))


func foot_at(p: Vector2) -> Rect2:
	return Rect2(foot.position + p, foot.size)


# ------------------------------------------------------------------ тень и пар

func refresh_shadow() -> void:
	_shadow.visible = state == State.PLACED and not is_wall
	_shadow.queue_redraw()


# Мягкая тень — ромб по следу вещи на поверхности, чуть сдвинутый от света.
func _draw_shadow() -> void:
	if is_wall:
		return
	var r := foot.grow(0.4)
	var pts := PackedVector2Array()
	for c in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		var p: Vector2 = c + Vector2(0.6, 0.2)
		pts.append((Iso.to_screen(Vector3(p.x, p.y, 0)) - Iso.to_screen(Vector3.ZERO)).round())
	_shadow.draw_colored_polygon(pts, SHADOW_COLOR)


func update_steam(on: bool) -> void:
	if not on:
		if _steam:
			_steam.visible = false
		return
	if _steam == null:
		_steam = Sprite2D.new()
		_steam.centered = false
		add_child(_steam)
	_steam.visible = true
	_steam.texture = STEAM_FRAMES[int(Time.get_ticks_msec() / 220) % STEAM_FRAMES.size()]
	_steam.position = Vector2(offset.x + texture.get_width() / 2 - 4, offset.y - 8)
