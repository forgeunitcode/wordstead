class_name ContinueCard
extends Control

## The title screen's Continue, as a card like a saved game: a little picture of the homestead
## (the barn and a hen, for the farm), CONTINUE, the homestead and day, the difficulty in
## its colour, and how complete the homestead is. Tap anywhere on it to play.
##
## Complete: how much of the homestead's sunflowers are grown on this difficulty, across the
## days open so far. Each day counts three steps (sprout, bud, full bloom).

signal pressed

var homestead := "The Farm"
var day := 1
var difficulty := "normal"
var percent := 0
var first_time := false  ## nothing played yet: it says START instead
var _font: Font
var _t := 0.0
var _down := false


static func completion(data: Dictionary, diff: String) -> int:
	var open := int(data["day"])
	var grown := 0
	for d in range(1, open + 1):
		grown += maxi(0, Save.grade(data, diff, d))
	return roundi(100.0 * grown / (3.0 * open))


func _ready() -> void:
	_font = ThemeDB.fallback_font
	custom_minimum_size = Vector2(0, 190)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_down = true
		elif _down:
			_down = false
			if Rect2(Vector2.ZERO, size).has_point(event.position):
				pressed.emit()
		accept_event()


func _draw() -> void:
	var press := 0.97 if _down else 1.0
	draw_set_transform(size * (1.0 - press) / 2.0, 0.0, Vector2(press, press))
	var r := Rect2(Vector2.ZERO, size)
	var glow := 0.5 + 0.5 * sin(_t * 2.2)
	var card := StyleBoxFlat.new()
	card.bg_color = Color("1c2a1e")
	card.border_color = Color("7fd067").lerp(Color("b9e6a6"), glow * 0.4)
	card.set_border_width_all(3)
	card.set_corner_radius_all(20)
	card.shadow_color = Color(0.36, 0.62, 0.3, 0.25 + 0.15 * glow)
	card.shadow_size = 10
	draw_style_box(card, r)

	# The picture: the homestead at golden hour, with today's sunflower.
	var pic := Rect2(14, 14, size.y - 28, size.y - 28)
	_picture(pic)

	var x := pic.end.x + 20
	var head := "START" if first_time else "CONTINUE"
	draw_string_outline(_font, Vector2(x, 50), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, 2, Color("8fc283"))  # a touch bolder
	draw_string(_font, Vector2(x, 50), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color("8fc283"))
	draw_string(_font, Vector2(x, 86), "%s · Day %d" % [homestead, day], HORIZONTAL_ALIGNMENT_LEFT, size.x - x - 20, 24, Color("e7eae6"))
	# The difficulty, as a tag in its colour.
	var name: String = {"easy": "Easy", "normal": "Normal", "hard": "Hard"}[difficulty]
	var col: Color = LevelSelect.DIFF_COLORS[difficulty]
	var tw := _font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	var tag := Rect2(x, 100, tw + 22, 28)
	var tb := StyleBoxFlat.new()
	tb.bg_color = Color(col, 0.18)
	tb.border_color = col
	tb.set_border_width_all(1)
	tb.set_corner_radius_all(14)
	draw_style_box(tb, tag)
	draw_string(_font, tag.position + Vector2(11, 20), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, col)
	# How complete, as a bar.
	var bar := Rect2(x, size.y - 28, size.x - x - 22, 10)
	var bb := StyleBoxFlat.new()
	bb.set_corner_radius_all(5)
	bb.bg_color = Color("0f1510")
	draw_style_box(bb, bar)
	if percent > 0:
		bb.bg_color = Color("f6c33b")
		draw_style_box(bb, Rect2(bar.position, Vector2(maxf(10.0, bar.size.x * percent / 100.0), bar.size.y)))
	var pt := "%d%%" % percent
	var pw := _font.get_string_size(pt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	draw_string(_font, Vector2(bar.end.x - pw, bar.position.y - 8), pt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("f6c33b"))
	draw_string(_font, Vector2(bar.position.x, bar.position.y - 8), "Complete", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("8d958c"))
	draw_set_transform(Vector2.ZERO)


func _picture(r: Rect2) -> void:
	var bands := [[0.0, Color("4c5a8a")], [0.4, Color("b9879a")], [0.62, Color("f2b880")], [0.66, Color("6f8f5a")], [1.0, Color("3f6a34")]]
	for i in bands.size() - 1:
		var y0: float = r.position.y + bands[i][0] * r.size.y
		var y1: float = r.position.y + bands[i + 1][0] * r.size.y
		draw_polygon(PackedVector2Array([Vector2(r.position.x, y0), Vector2(r.end.x, y0), Vector2(r.end.x, y1), Vector2(r.position.x, y1)]),
			PackedColorArray([bands[i][1], bands[i][1], bands[i + 1][1], bands[i + 1][1]]))
	draw_circle(r.position + Vector2(r.size.x * 0.82, r.size.y * 0.5), r.size.x * 0.09, Color("fbe3a0"))
	_barn(r.position + Vector2(r.size.x * 0.42, r.size.y * 0.7), r.size.x * 0.56)
	_chicken(r.position + Vector2(r.size.x * 0.8, r.size.y * 0.9), r.size.x * 0.32)
	# Rounded corners, cut with the card's colour.
	var e := StyleBoxFlat.new()
	e.draw_center = false
	e.set_corner_radius_all(14)
	e.set_border_width_all(2)
	e.border_color = Color("2f4a32")
	e.expand_margin_left = 1
	e.expand_margin_right = 1
	e.expand_margin_top = 1
	e.expand_margin_bottom = 1
	_cut_corners(r, 14.0, Color("1c2a1e"))
	draw_style_box(e, r)


## A red barn with white trim: gambrel roof, hayloft window and a cross-braced door.
## `base` is the middle of its bottom edge, `w` its width.
func _barn(base: Vector2, w: float) -> void:
	var h := w * 0.55
	var left := base.x - w / 2.0
	var top := base.y - h
	var red := Color("b8362f")
	var trim := Color("f4efe6")
	draw_rect(Rect2(left, top, w, h), red)
	draw_rect(Rect2(left + w * 0.82, top, w * 0.18, h), red.darkened(0.18))  # the shaded side
	# Gambrel roof.
	var roof := PackedVector2Array([
		Vector2(left - w * 0.06, top), Vector2(left + w * 0.12, top - h * 0.45),
		Vector2(base.x, top - h * 0.68), Vector2(left + w * 0.88, top - h * 0.45), Vector2(left + w * 1.06, top)])
	draw_colored_polygon(roof, Color("6e2420"))
	draw_polyline(roof, trim, maxf(1.5, w * 0.025))
	# Hayloft window.
	var win := Rect2(base.x - w * 0.09, top - h * 0.3, w * 0.18, h * 0.24)
	draw_rect(win, Color("3a1d18"))
	draw_rect(win, trim, false, maxf(1.0, w * 0.02))
	# The door, with its white X.
	var door := Rect2(base.x - w * 0.2, base.y - h * 0.7, w * 0.4, h * 0.7)
	draw_rect(door, red.darkened(0.1))
	var lw := maxf(1.5, w * 0.025)
	draw_rect(door, trim, false, lw)
	draw_line(door.position, door.end, trim, lw)
	draw_line(Vector2(door.position.x, door.end.y), Vector2(door.end.x, door.position.y), trim, lw)
	draw_rect(Rect2(left, top, w, h), trim, false, lw)


## A white hen pecking about. `foot` is where she stands, `s` her size.
func _chicken(foot: Vector2, s: float) -> void:
	var bob := sin(_t * 3.0) * s * 0.04
	var body := foot + Vector2(0, -s * 0.5 + bob)
	for dx in [-0.12, 0.1]:
		draw_line(foot + Vector2(dx * s, -s * 0.22), foot + Vector2(dx * s, 0), Color("e8a33c"), maxf(1.5, s * 0.06))
	# Tail feathers, then the body.
	draw_colored_polygon(PackedVector2Array([body + Vector2(s * 0.2, -s * 0.05), body + Vector2(s * 0.55, -s * 0.42), body + Vector2(s * 0.42, s * 0.12)]), Color("e6e1d8"))
	draw_set_transform(body, 0.0, Vector2(1.0, 0.78))
	draw_circle(Vector2.ZERO, s * 0.36, Color("fbf8f2"))
	draw_set_transform(Vector2.ZERO)
	draw_colored_polygon(PackedVector2Array([body + Vector2(-s * 0.08, -s * 0.06), body + Vector2(s * 0.22, -s * 0.02), body + Vector2(s * 0.04, s * 0.14)]), Color("e3ddd2"))  # wing
	var head := body + Vector2(-s * 0.3, -s * 0.32)
	draw_circle(head, s * 0.17, Color("fbf8f2"))
	draw_circle(head + Vector2(s * 0.02, -s * 0.17), s * 0.07, Color("d8342c"))  # comb
	draw_circle(head + Vector2(-s * 0.06, -s * 0.19), s * 0.06, Color("d8342c"))
	draw_circle(head + Vector2(-s * 0.1, s * 0.13), s * 0.05, Color("d8342c"))  # wattle
	draw_colored_polygon(PackedVector2Array([head + Vector2(-s * 0.15, -s * 0.03), head + Vector2(-s * 0.3, s * 0.03), head + Vector2(-s * 0.14, s * 0.07)]), Color("f2b73c"))
	draw_circle(head + Vector2(-s * 0.05, -s * 0.03), maxf(1.0, s * 0.035), Color("1b1d20"))


func _cut_corners(r: Rect2, rad: float, col: Color) -> void:
	var corners := [
		[r.position, r.position + Vector2(rad, rad), PI],
		[Vector2(r.end.x, r.position.y), Vector2(r.end.x - rad, r.position.y + rad), PI * 1.5],
		[r.end, r.end - Vector2(rad, rad), 0.0],
		[Vector2(r.position.x, r.end.y), Vector2(r.position.x + rad, r.end.y - rad), PI * 0.5],
	]
	for k in corners:
		var pts := PackedVector2Array([k[0]])
		for i in 9:
			var a: float = k[2] + i / 8.0 * PI / 2.0
			pts.append(k[1] + Vector2(cos(a), sin(a)) * rad)
		draw_colored_polygon(pts, col)
