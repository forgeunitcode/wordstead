class_name LevelSelect
extends Control

## Choose a day. Each card shows that day's best sunflower on the difficulty picked at the top,
## what the day brings, and three dots for the difficulties it's been played on. The next day
## opens once a day grows at least a sprout.

signal day_chosen(day: int)
signal back

var main: Node  ## for its buttons and its saved data
var _grid: GridContainer
var _about: Label
var _lead: Label
var _diff_buttons := {}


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
	var heading: Label = main._label("Choose a day", 34, Color("e7eae6"))
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(heading)

	_lead = main._label("", 19, Color("8d958c"), true)
	_lead.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	col.add_child(_lead)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)
	for key in Save.DIFFS:
		var b: Button = main._button(main.DIFFICULTY[key]["name"], false)
		b.custom_minimum_size = Vector2(0, 56)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			main.data["difficulty"] = key
			Save.store(main.data)
			main.sfx.play("tick")
			refresh())
		_diff_buttons[key] = b
		row.add_child(b)
	_about = main._label("", 18, Color("8d958c"), true)
	col.add_child(_about)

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
	refresh()


func refresh() -> void:
	var data: Dictionary = main.data
	var diff: String = data["difficulty"]
	for k in _diff_buttons:
		main._style(_diff_buttons[k], k == diff)
	_about.text = main.DIFFICULTY[diff]["about"]
	var played := 0
	for d in data["best"][diff]:
		played += 1
	_lead.text = ("Each sunflower is your best day on %s. Play any day again to grow it further, or carry on with the outlined one." % main.DIFFICULTY[diff]["name"]) if played > 0 \
		else "Every day you play grows a sunflower here. Start with the outlined one."
	for c in _grid.get_children():
		c.queue_free()
	var open: int = data["day"]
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

	func _ready() -> void:
		_font = ThemeDB.fallback_font
		mouse_filter = Control.MOUSE_FILTER_PASS  # so the list can still scroll

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_down = event.position
			elif _down.x >= 0 and event.position.distance_to(_down) < 14 and open:
				pressed.emit()
				_down = Vector2(-1, -1)

	func _draw() -> void:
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
		var base := Vector2(size.x / 2.0, 196)
		if open:
			Sunflower.draw(self, base, 150, maxf(0.0, grade))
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
		# Which difficulties this day has been played on; the ringed one is the one picked.
		if played.size() == 3 and open:
			for i in 3:
				var c := Vector2(size.x / 2.0 + (i - 1) * 18, size.y - 16)
				if i == diff_index:
					draw_arc(c, 6.5, 0, TAU, 16, Color("e7eae6"), 1.5)
				draw_circle(c, 4, Color("7fd067") if played[i] else Color("3a4048"))

	func _lock(c: Vector2) -> void:
		draw_arc(c + Vector2(0, -10), 14, PI, TAU, 16, Color("3a4048"), 6)
		draw_rect(Rect2(c + Vector2(-20, -10), Vector2(40, 32)), Color("3a4048"))
		draw_circle(c + Vector2(0, 4), 4, Color("141619"))
