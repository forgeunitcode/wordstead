extends Control

## The game's icon: three rows of letter tiles with SOW lit up, on a dark farm-green tile.
## `inset` leaves extra room round the edge for "maskable" icons, which phones crop to a circle.

var inset := 0.0


func _draw() -> void:
	var s := size.x
	var bg := Gradient.new()
	draw_rect(Rect2(Vector2.ZERO, size), Color("111317"))
	for i in 40:
		var k := i / 40.0
		draw_circle(Vector2(s * 0.75, s * 0.2), s * (1.0 - k) * 0.95, Color("1e3a22").lerp(Color("111317"), 1.0 - k * 0.9 + 0.1).lerp(Color("111317"), 0.0))
	var font := ThemeDB.fallback_font
	var area := s * (1.0 - inset * 2.0)
	var start := Vector2(s * inset, s * inset)
	var n := 3
	var cell := area * 0.8 / n
	var origin := start + Vector2(area * 0.1, area * 0.12)
	var rows := ["SOW", "PAE", "DIG"]
	var lit := [Color("f2b84b"), Color("e3a83c"), Color("d99a33")]
	for y in n:
		for x in n:
			var r := Rect2(origin + Vector2(x, y) * cell + Vector2(cell, cell) * 0.06, Vector2(cell, cell) * 0.88)
			var box := StyleBoxFlat.new()
			box.set_corner_radius_all(int(cell * 0.18))
			box.bg_color = lit[x] if y == 0 else Color("20242b")
			draw_style_box(box, r)
			var ch: String = rows[y][x]
			var fs := int(cell * 0.56)
			var w := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(font, r.get_center() + Vector2(-w / 2.0, fs * 0.36), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("111317") if y == 0 else Color("e7eae6"))
	# A sprout growing out of the top row.
	var base := origin + Vector2(cell * 1.5, cell * 0.02)
	var leaf := Color("8fc283")
	draw_line(base, base + Vector2(0, -cell * 0.32), leaf, maxf(2.0, s * 0.014))
	draw_colored_polygon(PackedVector2Array([base + Vector2(0, -cell * 0.28), base + Vector2(-cell * 0.26, -cell * 0.42), base + Vector2(-cell * 0.08, -cell * 0.2)]), leaf)
	draw_colored_polygon(PackedVector2Array([base + Vector2(0, -cell * 0.3), base + Vector2(cell * 0.28, -cell * 0.48), base + Vector2(cell * 0.1, -cell * 0.22)]), leaf)
