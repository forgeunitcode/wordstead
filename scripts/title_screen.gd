class_name TitleScreen
extends Control

## The title screen: a still, painted farm at golden hour, the name dropping in as letter tiles,
## and the buttons on a panel over the fields (main.gd adds them to `menu`). The painting is
## drawn once; only the tiles move.

var menu: VBoxContainer
var _t := 0.0
var _font: Font
var _painting: Control
var _logo: Control
var _panel: PanelContainer
var _laid := Vector2.ZERO


func _ready() -> void:
	_font = ThemeDB.fallback_font
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	_painting = Control.new()
	_painting.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_painting.draw.connect(_paint)
	add_child(_painting)

	_logo = Control.new()
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_logo.draw.connect(_draw_logo)
	add_child(_logo)

	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.067, 0.075, 0.09, 0.82)
	sb.set_corner_radius_all(22)
	sb.set_content_margin_all(24)
	sb.border_color = Color(1, 1, 1, 0.08)
	sb.set_border_width_all(1)
	_panel.add_theme_stylebox_override("panel", sb)
	add_child(_panel)
	menu = VBoxContainer.new()
	menu.add_theme_constant_override("separation", 12)
	_panel.add_child(menu)


func _place() -> void:
	_painting.position = Vector2.ZERO
	_painting.size = size
	_painting.queue_redraw()
	_logo.position = Vector2.ZERO
	_logo.size = size
	var w := minf(size.x - 48, 600)
	_panel.custom_minimum_size = Vector2(w, 0)
	_panel.size = Vector2(w, 0)
	_panel.position = Vector2((size.x - w) / 2.0, size.y * 0.5)


func _process(delta: float) -> void:
	_t += delta
	if size != _laid:
		_laid = size
		_place()
	if _t < 3.0:
		_logo.queue_redraw()  # the tiles settle, then everything holds still


# ---------------------------------------------------------------- the painting

func _grad(top: float, bottom: float, stops: Array) -> void:
	## Horizontal bands from `top` to `bottom`, through the colours in `stops`.
	var w := size.x
	for i in stops.size() - 1:
		var y0 := lerpf(top, bottom, float(i) / (stops.size() - 1))
		var y1 := lerpf(top, bottom, float(i + 1) / (stops.size() - 1))
		_painting.draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(w, y0), Vector2(w, y1), Vector2(0, y1)]),
			PackedColorArray([stops[i], stops[i], stops[i + 1], stops[i + 1]]))


func _ridge(base: float, amp: float, waves: Array, col: Color, rng: RandomNumberGenerator, dabs := 0) -> void:
	## A hill line across the picture, filled down to the bottom, with brush dabs on it.
	var w := size.x
	var pts := PackedVector2Array()
	for k in 41:
		var x := w * k / 40.0
		var y := base
		for wv in waves:
			y += sin(x / w * TAU * wv[0] + wv[1]) * amp * wv[2]
		pts.append(Vector2(x, y))
	# Filled as upright strips, which always draw.
	var cols := PackedColorArray([col, col, col, col])
	for k in 40:
		_painting.draw_primitive(PackedVector2Array([pts[k], pts[k + 1], Vector2(pts[k + 1].x, size.y), Vector2(pts[k].x, size.y)]), cols, PackedVector2Array())
	for i in dabs:
		var x := rng.randf_range(0, w)
		var y := base + rng.randf_range(-amp * 0.3, amp * 1.6)
		var c := col.lightened(rng.randf_range(-0.08, 0.1))
		c.a = 0.35
		_painting.draw_circle(Vector2(x, y), rng.randf_range(2, 6), c)


func _paint() -> void:
	var w := size.x
	var h := size.y
	if w < 200 or h < 200:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 41  # the same picture every time
	var horizon := h * 0.40
	var sun := Vector2(w * 0.68, horizon - h * 0.02)

	# Sky: dusky blue overhead, warming to gold at the horizon.
	_grad(0, horizon + h * 0.15, [Color("26355a"), Color("4c5a8a"), Color("b9879a"), Color("eda67c"), Color("f7d48e")])
	# Long streaks of cloud catching the light.
	for i in 7:
		var y := rng.randf_range(h * 0.12, horizon - h * 0.06)
		var x := rng.randf_range(-w * 0.2, w * 0.9)
		var len := rng.randf_range(w * 0.25, w * 0.6)
		var warm := Color("f4b38c").lerp(Color("e78c8c"), rng.randf())
		warm.a = 0.35 + 0.25 * (y / horizon)
		_painting.draw_set_transform(Vector2(x + len / 2.0, y), 0.0, Vector2(len / 20.0, rng.randf_range(0.25, 0.5)))
		_painting.draw_circle(Vector2.ZERO, 10, warm)
		_painting.draw_set_transform(Vector2.ZERO)
	# The low sun and its glow.
	for i in 8:
		_painting.draw_circle(sun, w * (0.09 + i * 0.05), Color(1.0, 0.85, 0.55, 0.07))
	_painting.draw_circle(sun, w * 0.085, Color("fff0c2"))

	# Hills, far to near: hazy violet, then blue-green, then the farm's green.
	_ridge(horizon + 6, h * 0.025, [[1.3, 0.4, 1.0], [3.1, 1.0, 0.4]], Color("9b8fb0"), rng, 40)
	_ridge(horizon + h * 0.03, h * 0.022, [[0.9, 2.0, 1.0], [2.4, 0.3, 0.5]], Color("6f7f9c"), rng, 60)
	# A line of trees along the middle hill.
	for i in 22:
		var x := w * (i + 0.3 * rng.randf()) / 22.0
		var y := horizon + h * 0.055 + sin(x / w * 5.0) * h * 0.006
		var r := rng.randf_range(w * 0.014, w * 0.024)
		_painting.draw_circle(Vector2(x, y - r * 0.6), r, Color("3d5a4c"))
		_painting.draw_circle(Vector2(x - r * 0.3, y - r * 0.9), r * 0.6, Color("4a6b56"))
	_ridge(horizon + h * 0.07, h * 0.018, [[0.7, 1.2, 1.0], [1.9, 2.5, 0.4]], Color("587d4a"), rng, 120)

	# The barn on the hill, lit from the sun.
	var bx := w * 0.2
	var by := horizon + h * 0.075
	var bw := w * 0.13
	var bh := bw * 0.75
	_painting.draw_colored_polygon(PackedVector2Array([Vector2(bx - bw * 0.58, by - bh), Vector2(bx, by - bh * 1.55), Vector2(bx + bw * 0.58, by - bh)]), Color("6a2620"))
	_painting.draw_rect(Rect2(bx - bw / 2.0, by - bh, bw, bh), Color("a8392f"))
	_painting.draw_rect(Rect2(bx + bw * 0.25, by - bh, bw * 0.25, bh), Color("c8513f"))  # the sunlit side
	_painting.draw_rect(Rect2(bx - bw * 0.14, by - bh * 0.62, bw * 0.28, bh * 0.62), Color("efe0c6"))
	_painting.draw_rect(Rect2(bx - bw * 0.11, by - bh * 0.58, bw * 0.22, bh * 0.58), Color("7e2b23"))
	_painting.draw_rect(Rect2(bx - bw * 0.95, by - bh * 1.4, bw * 0.28, bh * 1.4), Color("a9a49a"))  # the silo
	_painting.draw_circle(Vector2(bx - bw * 0.81, by - bh * 1.4), bw * 0.14, Color("8f8a80"))

	# Fields: rows running away to the horizon, gold and green, painted in dabs.
	var top := horizon + h * 0.085
	var vp := Vector2(sun.x, horizon)
	var rows := 14
	for i in rows:
		var x0 := lerpf(-w * 1.2, w * 2.2, float(i) / rows)
		var x1 := lerpf(-w * 1.2, w * 2.2, float(i + 1) / rows)
		var col := Color("d6a648") if i % 2 == 0 else Color("6f9a45")
		col = col.lerp(Color("eac27a"), 0.15)
		var a := vp.lerp(Vector2(x0, h), (top - vp.y) / (h - vp.y))
		var b := vp.lerp(Vector2(x1, h), (top - vp.y) / (h - vp.y))
		_painting.draw_primitive(PackedVector2Array([a, b, Vector2(x1, h), Vector2(x0, h)]), PackedColorArray([col, col, col, col]), PackedVector2Array())
	# Texture: strokes along the rows, bigger towards the front.
	for i in 900:
		var y := rng.randf_range(top, h)
		var depth := (y - top) / (h - top)
		var x := rng.randf_range(0, w)
		var dir := (Vector2(x, y) - vp).normalized()
		var len := 4.0 + depth * 14.0
		var c := Color("f0cf86") if rng.randf() < 0.5 else Color("4f7a34")
		c.a = 0.25 + depth * 0.25
		_painting.draw_line(Vector2(x, y), Vector2(x, y) + dir * len, c, 1.0 + depth * 2.0)
	# Sunflowers along the edge of the near field, facing the sun.
	for i in 9:
		var x := w * (0.04 + i * 0.115) + rng.randf_range(-8, 8)
		var hgt := h * rng.randf_range(0.075, 0.1)
		Sunflower.draw(_painting, Vector2(x, top + h * 0.04 + rng.randf_range(0, h * 0.02)), hgt, 3.0, rng.randf_range(-0.3, 0.3))
	# Evening light washing over everything near the sun, shade at the bottom.
	_painting.draw_polygon(PackedVector2Array([Vector2(0, top), Vector2(w, top), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([Color(1, 0.85, 0.6, 0.12), Color(1, 0.85, 0.6, 0.18), Color(0.07, 0.07, 0.1, 0.55), Color(0.07, 0.07, 0.1, 0.55)]))
	# A few birds heading home.
	for i in 5:
		var p := Vector2(w * rng.randf_range(0.35, 0.9), h * rng.randf_range(0.14, 0.3))
		var s := rng.randf_range(5, 9)
		_painting.draw_polyline(PackedVector2Array([p + Vector2(-s, -s * 0.4), p, p + Vector2(s, -s * 0.4)]), Color("2b2a3a", 0.7), 2)


# ---------------------------------------------------------------- the name

## The name, as tiles that drop in one after another and settle with a bounce, and a sprout.
func _draw_logo() -> void:
	var w := size.x
	if w < 200:
		return
	var word := "WORDSTEAD"
	var colors: Array[Color] = [Color("f2b84b"), Color("6fb7e0"), Color("e889a3"), Color("9ad07a")]
	var tile := minf((w - 60) / word.length() - 6, 74)
	var total := word.length() * (tile + 6) - 6
	var x0 := (w - total) / 2.0
	var y0 := size.y * 0.07
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(int(tile * 0.2))
	box.shadow_color = Color(0, 0, 0, 0.35)
	box.shadow_size = 8
	box.shadow_offset = Vector2(0, 5)
	for i in word.length():
		var k := clampf((_t - 0.15 - i * 0.08) / 0.45, 0.0, 1.0)
		var bounce := 1.0 - pow(1.0 - k, 3.0)
		var y := lerpf(-tile * 2.0, y0, bounce)
		var r := Rect2(x0 + i * (tile + 6), y, tile, tile * 1.12)
		box.bg_color = colors[i % colors.size()] if i < 4 else Color("fbf6ea")
		_logo.draw_style_box(box, r)
		var fs := int(tile * 0.62)
		var ch := word[i]
		var cw := _font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		_logo.draw_string(_font, r.get_center() + Vector2(-cw / 2.0, fs * 0.36), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("1b1d20"))
	var g := clampf((_t - 1.2) / 0.8, 0.0, 1.0)
	if g > 0.0:
		var s := Vector2(x0 + tile / 2.0, y0)
		_logo.draw_line(s, s + Vector2(0, -tile * 0.45 * g), Color("5fae47"), 4)
		_logo.draw_colored_polygon(PackedVector2Array([s + Vector2(0, -tile * 0.38 * g), s + Vector2(-tile * 0.3 * g, -tile * 0.55 * g), s + Vector2(-tile * 0.06, -tile * 0.3 * g)]), Color("7fbf5a"))
		_logo.draw_colored_polygon(PackedVector2Array([s + Vector2(0, -tile * 0.42 * g), s + Vector2(tile * 0.32 * g, -tile * 0.62 * g), s + Vector2(tile * 0.06, -tile * 0.34 * g)]), Color("7fbf5a"))
	var tag := "Find the words. Run the farm."
	var tw := _font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	var a := clampf((_t - 1.0) / 0.6, 0.0, 1.0)
	var ty := y0 + tile * 1.12 + 42
	_logo.draw_string_outline(_font, Vector2((w - tw) / 2.0, ty), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 8, Color(0.1, 0.12, 0.2, a * 0.7))
	_logo.draw_string(_font, Vector2((w - tw) / 2.0, ty), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 1, 1, a))
