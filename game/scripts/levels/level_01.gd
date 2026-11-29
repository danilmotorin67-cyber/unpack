# Уровень 1 — кухня.
# Геометрия комнаты, поверхности и дверцы генерируются вместе с артом
# (tools/room_kitchen.py -> scripts/art_data.gd). Здесь — правила и коробки.
#   allowed — на какие типы мест (tag зоны) предмет ставить правильно
#   snd     — звук, когда предмет ставят: материал (wood, ceramic...) или особый звук
#             (squeak, bounce, drum, beep, bell, page, rattle, chime)
#   stack   — группа для стопок: вещь можно поставить на другую вещь той же
#             группы (тарелки, книги, одежда...)
#   music   — фоновая тема комнаты: music, music_evening, music_play
extends RefCounted

const DATA := {
	"room": "kitchen",
	"title": "КУХНЯ",
	"music": "music",
	"done_text": "КУХНЯ ГОТОВА!",
	"items": {
		"plates": {"allowed": ["shelf"], "snd": "ceramic", "stack": "dishes"},
		"bowl": {"allowed": ["shelf"], "snd": "ceramic", "stack": "dishes"},
		"mug_yellow": {"allowed": ["shelf"], "snd": "ceramic"},
		"mug_blue": {"allowed": ["shelf"], "snd": "ceramic"},
		"glass": {"allowed": ["shelf"], "snd": "glass"},
		"spices": {"allowed": ["shelf", "counter"], "snd": "glass"},
		"pot": {"allowed": ["stove"], "snd": "metal"},
		"pan": {"allowed": ["stove"], "snd": "metal"},
		"kettle": {"allowed": ["stove", "counter"], "snd": "metal"},
		"cutting_board": {"allowed": ["counter"], "snd": "wood"},
		"knife_block": {"allowed": ["counter"], "snd": "wood"},
		"soap": {"allowed": ["counter", "sill"], "snd": "plastic"},
		"plant": {"allowed": ["sill", "counter"], "snd": "plant"},
		"milk": {"allowed": ["fridge"], "snd": "paper"},
		"cheese": {"allowed": ["fridge"], "snd": "soft"},
		"wall_clock": {"allowed": ["wall"], "snd": "plastic"},
		"painting_small": {"allowed": ["wall"], "snd": "wood"},
	},
	# x, y — мировые координаты центра коробки на полу
	"boxes": [
		{"x": 62, "y": 64, "items": ["plates", "bowl", "mug_yellow", "mug_blue", "glass"]},
		{"x": 92, "y": 102, "items": ["pot", "pan", "kettle", "cutting_board", "knife_block", "wall_clock"]},
		{"x": 126, "y": 78, "items": ["soap", "plant", "milk", "cheese", "spices", "painting_small"]},
	],
}
