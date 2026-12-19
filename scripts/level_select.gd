class_name LevelSelect
extends Control

## Select level. At the top, the homesteads as two picture tiles: the farm, and the frozen
## forest still to come. Under them, a smaller Easy / Normal / Hard switch, then the chosen
## homestead's days. Each day card shows its best sunflower on the picked difficulty, what the
## day brings, and three dots for the difficulties it's been played on. The next day opens once
## a day grows at least a sprout.
##
## The homestead tiles are big pictures and the difficulty is a slim switch, so changing
## homestead reads as going somewhere else and changing difficulty as a setting for the days.
## Switching difficulty slides the switch's coloured knob and flips the day cards over.

signal day_chosen(day: int)
signal back

## The homesteads, in order. Only the farm can be played so far.
const HOMESTEADS := [
	{"id": "farm", "name": "The Farm", "open": true},
	{"id": "forest", "name": "Frozen Forest", "open": false},
]
## Each difficulty's colour: on the switch's knob and on the day cards' dots.
const DIFF_COLORS := {"easy": Color("7fd067"), "normal": Color("f2c14b"), "hard": Color("ec6f5e")}

var main: Node  ## for its buttons and its saved data
var homestead := "farm"
var _grid: GridContainer
var _about: Label
var _lead: Label
var _switch: DiffSwitch
var _tiles := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color("111317")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	margin.add_child(col)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	col.add_child(top)
	var back_btn: Button = main._button("Back", false)
	back_btn.custom_minimum_size = Vector2(120, 56)
	back_btn.pressed.connect(func(): back.emit())
	top.add_child(back_btn)
	var heading: Label = main._label("Select level", 34, Color("e7eae6"))
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(heading)

	# The homesteads.
	var places := HBoxContainer.new()
	places.add_theme_constant_override("separation", 14)
	col.add_child(places)
	for h in HOMESTEADS:
		var tile := HomesteadTile.new()
		tile.id = h["id"]
		tile.title = h["name"]
		tile.open = h["open"]
		tile.custom_minimum_size = Vector2(0, 210)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.pressed.connect(func(): _pick_homestead(h))
		_tiles[h["id"]] = tile
		places.add_child(tile)

	# The difficulty, as a slim switch beside the days' heading.
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 12)
	col.add_child(bar)
	var days: Label = main._label("DAYS", 17, Color("8d958c"))
	days.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	days.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(days)
	_switch = DiffSwitch.new()
	_switch.custom_minimum_size = Vector2(390, 54)
	_switch.chosen.connect(func(key):
		if key == main.data["difficulty"]:
			return
		main.data["difficulty"] = key
		Save.store(main.data)
		main.sfx.play("tick")
		refresh(true))
	bar.add_child(_switch)
	_about = main._label("", 17, Color("8d958c"), true)
	_about.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	col.add_child(_about)

	_lead = main._label("", 18, Color("8d958c"), true)
	_lead.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	col.add_child(_lead)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(_grid)
	refresh(false)


func _pick_homestead(h: Dictionary) -> void:
	if not h["open"]:
		main.sfx.play("no")
		_tiles[h["id"]].nudge()
		return
	homestead = h["id"]
	main.sfx.play("tick")
	refresh(true)


func refresh(animate: bool) -> void:
	var data: Dictionary = main.data
	var diff: String = data["difficulty"]
	for id in _tiles:
		_tiles[id].selected = id == homestead
		_tiles[id].blooms = Save.blooms(data) if id == "farm" else 0
	_switch.set_value(diff, animate)
	_about.text = main.DIFFICULTY[diff]["about"]
	var played := 0
	for d in data["best"][diff]:
		played += 1
	_lead.text = ("Each sunflower is your best day on %s. Play any day again to grow it further, or carry on with the outlined one." % main.DIFFICULTY[diff]["name"]) if played > 0 \
		else "Every day you play grows a sunflower here. Start with the outlined one."
	for c in _grid.get_children():
		c.queue_free()
	var open: int = data["day"]
	var i := 0
	for n in range(1, maxi(open + 2, 6) + 1):
		var card := DayCard.new()
		card.day = n
		card.open = n <= open
		card.current = n == open
		card.grade = Save.grade(data, diff, n)
		for k in Save.DIFFS:
			card.played.append(Save.grade(data, k, n) >= 0)
		card.diff_index = Save.DIFFS.find(diff)
		card.custom_minimum_size = Vector2(0, 320)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.pressed.connect(func(): day_chosen.emit(n))
		_grid.add_child(card)
		if animate:
			card.flip_in(i * 0.05)
		i += 1


## What's new on a day, for its card.
static func whats_new(day: int) -> String:
	match day:
		1:
			return "Sowing, watering, picking, crows and hens"
		2:
			return "New: the cow, weeds and slanting words"
		3:
			return "New: a muddy ditch and a broken fence"
		4:
			return "New: the sheep, and words every way"
	return "A busier day: %d jobs" % Farm.new(day).goal


## Easy / Normal / Hard on one slim track. The picked one sits on a knob in its colour, which
## slides across when another is picked.
class DiffSwitch extends Control:
	signal chosen(key: String)

	var _value := "normal"
	var _knob := 1.0  ## where the knob is, 0 to 2
	var _font: Font

	func _ready() -> void:
		_font = ThemeDB.fallback_font
		mouse_filter = Control.MOUSE_FILTER_STOP

	func set_value(key: String, animate: bool) -> void:
		_value = key
		var to := float(Save.DIFFS.find(key))
		if animate:
			create_tween().tween_method(func(v): _knob = v; queue_redraw(), _knob, to, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		else:
			_knob = to
			queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			var i := clampi(int(event.position.x / (size.x / 3.0)), 0, 2)
			chosen.emit(Save.DIFFS[i])
			accept_event()

	func _draw() -> void:
		var track := StyleBoxFlat.new()
		track.bg_color = Color("1b1f25")
		track.border_color = Color("2b3038")
		track.set_border_width_all(1)
		track.set_corner_radius_all(int(size.y / 2.0))
		draw_style_box(track, Rect2(Vector2.ZERO, size))
		var seg := size.x / 3.0
		# The knob, coloured between its neighbours while it slides.
		var lo := int(floorf(_knob))
		var hi := mini(lo + 1, 2)
		var col: Color = LevelSelect.DIFF_COLORS[Save.DIFFS[lo]].lerp(LevelSelect.DIFF_COLORS[Save.DIFFS[hi]], _knob - lo)
		var knob := StyleBoxFlat.new()
		knob.bg_color = col
		knob.set_corner_radius_all(int(size.y / 2.0) - 4)
		draw_style_box(knob, Rect2(Vector2(_knob * seg + 4, 4), Vector2(seg - 8, size.y - 8)))
		for i in 3:
			var key: String = Save.DIFFS[i]
			var name: String = ["Easy", "Normal", "Hard"][i]
			var on := absf(_knob - i) < 0.5
			var w := _font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
			var x := seg * i + (seg - w) / 2.0
			if not on:
				draw_circle(Vector2(x - 12, size.y / 2.0), 5, LevelSelect.DIFF_COLORS[key])
			draw_string(_font, Vector2(x + (0 if on else 4), size.y / 2.0 + 7), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("1b1d20") if on else Color("c9cfc6"))


## A homestead as a picture tile: the farm at golden hour with a sunflower, or the frozen
## forest under snow. The chosen one is outlined; one still to come is dimmed and says so.
class HomesteadTile extends Control:
	signal pressed

	var id := "farm"
	var title := ""
	var open := true
	var selected := false:
		set(v):
			selected = v
			queue_redraw()
	var blooms := 0:
		set(v):
			blooms = v
			queue_redraw()
	var _font: Font
	var _nudge := 0.0

	func _ready() -> void:
		_font = ThemeDB.fallback_font
		mouse_filter = Control.MOUSE_FILTER_STOP

	func nudge() -> void:
		_nudge = 1.0

	func _process(delta: float) -> void:
		if _nudge > 0.0:
			_nudge = maxf(0.0, _nudge - delta * 2.5)
			queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			pressed.emit()
			accept_event()

	func _draw() -> void:
		draw_set_transform(Vector2(sin(_nudge * 30.0) * 8.0 * _nudge, 0))
		var r := Rect2(Vector2.ZERO, size)
		var radius := 18
		# The picture, clipped to the tile's rounded shape by drawing it in bands inside a mask.
		var bands: Array = []
		if id == "farm":
			bands = [[0.0, Color("4c5a8a")], [0.35, Color("b9879a")], [0.58, Color("f2b880")], [0.62, Color("6f8f5a")], [1.0, Color("3f6a34")]]
		else:
			bands = [[0.0, Color("1d2b45")], [0.4, Color("4e6c95")], [0.6, Color("9fb8d6")], [0.64, Color("dfe8f2")], [1.0, Color("c3d2e3")]]
		for i in bands.size() - 1:
			var y0: float = bands[i][0] * size.y
			var y1: float = bands[i + 1][0] * size.y
			draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(size.x, y0), Vector2(size.x, y1), Vector2(0, y1)]),
				PackedColorArray([bands[i][1], bands[i][1], bands[i + 1][1], bands[i + 1][1]]))
		if id == "farm":
			_farm_art()
		else:
			_forest_art()
		# Round the corners off with the page colour, then the name on a dark strip.
		_corners(radius, Color("111317"))
		var strip := Rect2(0, size.y - 54, size.x, 54)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.07, 0.08, 0.09, 0.78)
		sb.corner_radius_bottom_left = radius
		sb.corner_radius_bottom_right = radius
		draw_style_box(sb, strip)
		draw_string(_font, Vector2(16, size.y - 20), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("e7eae6"))
		var note := ""
		if not open:
			note = "Coming soon"
		elif blooms > 0:
			note = "%d in bloom" % blooms
		if note != "":
			var nw := _font.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			draw_string(_font, Vector2(size.x - nw - 14, size.y - 22), note, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("f6c33b") if open else Color("9fb8d6"))
		if not open:
			draw_rect(Rect2(0, 0, size.x, size.y - 54), Color(0.07, 0.08, 0.09, 0.35))
			_lock(Vector2(size.x - 30, 34))
		# The outline: bright when chosen.
		var edge := StyleBoxFlat.new()
		edge.draw_center = false
		edge.set_corner_radius_all(radius)
		edge.border_color = Color("7fd067") if selected else Color("2b3038")
		edge.set_border_width_all(4 if selected else 1)
		draw_style_box(edge, r)
		draw_set_transform(Vector2.ZERO)

	func _farm_art() -> void:
		var w := size.x
		var h := size.y
		draw_circle(Vector2(w * 0.78, h * 0.5), h * 0.11, Color("fbe3a0"))
		var hill := PackedVector2Array([Vector2(0, h * 0.6)])
		for i in 9:
			var x := w * i / 8.0
			hill.append(Vector2(x, h * 0.56 - sin(i * 0.9) * h * 0.04))
		hill.append(Vector2(w, h * 0.66))
		hill.append(Vector2(0, h * 0.66))
		draw_colored_polygon(hill, Color("6f7f9c"))
		# A little barn.
		var bx := w * 0.12
		var by := h * 0.62
		draw_rect(Rect2(bx, by - h * 0.12, w * 0.14, h * 0.12), Color("b8362f"))
		draw_colored_polygon(PackedVector2Array([Vector2(bx - 4, by - h * 0.12), Vector2(bx + w * 0.07, by - h * 0.2), Vector2(bx + w * 0.14 + 4, by - h * 0.12)]), Color("7a1f1b"))
		# Field rows.
		for i in 4:
			var y := h * (0.68 + i * 0.07)
			draw_line(Vector2(0, y), Vector2(w, y + 6), Color("5a7d3e"), 4)
		Sunflower.draw(self, Vector2(w * 0.6, h - 60), 118, 3.0, 0.1)

	func _forest_art() -> void:
		var w := size.x
		var h := size.y
		# Pines in two rows, snow on their shoulders.
		var trees := [[0.12, 0.66, 0.5, Color("2f4f56")], [0.36, 0.64, 0.42, Color("2f4f56")], [0.86, 0.66, 0.46, Color("2f4f56")],
			[0.25, 0.8, 0.62, Color("1f3a40")], [0.66, 0.82, 0.7, Color("1f3a40")]]
		for t in trees:
			_pine(Vector2(w * t[0], h * t[1]), h * t[2], t[3])
		# Falling snow.
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for i in 26:
			draw_circle(Vector2(rng.randf() * w, rng.randf() * (h - 60)), rng.randf_range(1.5, 3.2), Color(1, 1, 1, 0.75))
		# A snowflake, the forest's sign.
		var c := Vector2(w * 0.5, h * 0.34)
		for i in 6:
			var a := i * TAU / 6.0
			var d := Vector2(cos(a), sin(a))
			draw_line(c, c + d * 30, Color("f4f8fc"), 4)
			for k in [0.55, 0.8]:
				var p: Vector2 = c + d * 30 * k
				draw_line(p, p + d.rotated(0.7) * 9, Color("f4f8fc"), 3)
				draw_line(p, p + d.rotated(-0.7) * 9, Color("f4f8fc"), 3)

	func _pine(base: Vector2, tall: float, col: Color) -> void:
		draw_rect(Rect2(base.x - 4, base.y - tall * 0.12, 8, tall * 0.12), Color("4a3524"))
		for i in 3:
			var y := base.y - tall * (0.1 + i * 0.27)
			var half := tall * (0.32 - i * 0.08)
			var peak := y - tall * 0.38
			draw_colored_polygon(PackedVector2Array([Vector2(base.x - half, y), Vector2(base.x, peak), Vector2(base.x + half, y)]), col)
			draw_colored_polygon(PackedVector2Array([Vector2(base.x - half * 0.45, peak + tall * 0.17), Vector2(base.x, peak), Vector2(base.x + half * 0.45, peak + tall * 0.17)]), Color("e8f0f7"))

	func _corners(radius: int, page: Color) -> void:
		# Fills each corner outside a quarter circle with the page colour.
		var r := float(radius)
		var corners := [
			[Vector2(0, 0), Vector2(r, r), PI],
			[Vector2(size.x, 0), Vector2(size.x - r, r), PI * 1.5],
			[Vector2(size.x, size.y), Vector2(size.x - r, size.y - r), 0.0],
			[Vector2(0, size.y), Vector2(r, size.y - r), PI * 0.5],
		]
		for k in corners:
			var pts := PackedVector2Array([k[0]])
			for i in 9:
				var a: float = k[2] + i / 8.0 * PI / 2.0
				pts.append(k[1] + Vector2(cos(a), sin(a)) * r)
			draw_colored_polygon(pts, page)

	func _lock(c: Vector2) -> void:
		draw_arc(c + Vector2(0, -8), 11, PI, TAU, 16, Color("e7eae6"), 5)
		draw_rect(Rect2(c + Vector2(-16, -8), Vector2(32, 26)), Color("e7eae6"))
		draw_circle(c + Vector2(0, 4), 3.5, Color("1d2b45"))


class DayCard extends Control:
	signal pressed

	var day := 1
	var open := false
	var current := false
	var grade := -1  ## -1 not played on this difficulty
	var played: Array = []  ## easy, normal, hard
	var diff_index := 1
	var _font: Font
	var _down := Vector2(-1, -1)
	var _flip := 1.0  ## 0 edge-on, 1 facing: cards turn over when the difficulty changes

	func _ready() -> void:
		_font = ThemeDB.fallback_font
		mouse_filter = Control.MOUSE_FILTER_PASS  # so the list can still scroll

	func flip_in(delay: float) -> void:
		_flip = 0.0
		var tw := create_tween()
		tw.tween_interval(delay)
		tw.tween_method(func(v): _flip = v; queue_redraw(), 0.0, 1.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_down = event.position
			elif _down.x >= 0 and event.position.distance_to(_down) < 14 and open:
				pressed.emit()
				_down = Vector2(-1, -1)

	func _draw() -> void:
		var sx := maxf(0.02, _flip)
		draw_set_transform(Vector2(size.x * (1.0 - sx) / 2.0, 0), 0.0, Vector2(sx, 1.0))
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(16)
		box.bg_color = Color("181b21") if open else Color("141619")
		box.border_color = Color("7fd067") if current else Color("2b3038")
		box.set_border_width_all(3 if current else 1)
		draw_style_box(box, Rect2(Vector2.ZERO, size))
		var ink := Color("e7eae6") if open else Color("5b6058")
		var title := "Day %d" % day
		var tw := _font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		draw_string(_font, Vector2((size.x - tw) / 2.0, 34), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, ink)
		# The sunflower, or soil waiting for one, or a lock.
		var base := Vector2(size.x / 2.0, 200)
		if open:
			Sunflower.draw(self, base, 132, maxf(0.0, grade))
		else:
			_lock(Vector2(size.x / 2.0, 130))
		var sub := ""
		if not open:
			sub = "Grow a sprout on Day %d" % (day - 1)
		elif grade >= 0:
			sub = Sunflower.NAMES[grade]
		else:
			sub = "Not played yet" if not current else "Ready"
		var sw := _font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		var sub_col := Color("f6c33b") if grade == 3 else Color("8d958c")
		if sw > size.x - 16:
			draw_multiline_string(_font, Vector2(8, 222), sub, HORIZONTAL_ALIGNMENT_CENTER, size.x - 16, 15, 2, sub_col)
		else:
			draw_string(_font, Vector2((size.x - sw) / 2.0, 228), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, sub_col)
		if open:
			draw_multiline_string(_font, Vector2(10, 256), LevelSelect.whats_new(day), HORIZONTAL_ALIGNMENT_CENTER, size.x - 20, 15, 2, Color("8d958c"))
		# Which difficulties this day has been played on, each in its colour; the ringed one is
		# the one picked.
		if played.size() == 3 and open:
			for i in 3:
				var c := Vector2(size.x / 2.0 + (i - 1) * 18, size.y - 16)
				if i == diff_index:
					draw_arc(c, 6.5, 0, TAU, 16, Color("e7eae6"), 1.5)
				draw_circle(c, 4, LevelSelect.DIFF_COLORS[Save.DIFFS[i]] if played[i] else Color("3a4048"))
		draw_set_transform(Vector2.ZERO)

	func _lock(c: Vector2) -> void:
		draw_arc(c + Vector2(0, -10), 14, PI, TAU, 16, Color("3a4048"), 6)
		draw_rect(Rect2(c + Vector2(-20, -10), Vector2(40, 32)), Color("3a4048"))
		draw_circle(c + Vector2(0, 4), 4, Color("141619"))
