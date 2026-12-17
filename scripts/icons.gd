class_name Icons
extends RefCounted

## Little pictures for each kind of need, drawn in code: a drop for thirsty, a crow for crows.
## Used on the farm's bubbles and on the cards. `ci` is whatever is drawing, `c` the centre,
## `s` the size (about the icon's width).

static func draw(ci: CanvasItem, kind: String, c: Vector2, s: float, ink := Color("111317")) -> void:
	var k := s / 24.0  # drawn on a 24-unit grid
	var p := func(x: float, y: float) -> Vector2: return c + Vector2(x, y) * k
	match kind:
		"water":
			var drop := PackedVector2Array()
			for i in 17:
				var a := -PI / 2.0 + PI * 0.22 + i * (PI * 1.56) / 16.0  # round bottom, open at the top
				drop.append(p.call(cos(a) * 6.5, 3 + sin(a) * 6.5))
			drop.append(p.call(0, -9))
			ci.draw_colored_polygon(drop, ink)
		"sow":
			for o in [Vector2(-5, 2), Vector2(0, -3), Vector2(5, 2), Vector2(0, 6)]:
				ci.draw_circle(p.call(o.x, o.y), 2.6 * k, ink)
			ci.draw_line(p.call(-9, 9), p.call(9, 9), ink, 2.0 * k)
		"pick":
			ci.draw_colored_polygon(PackedVector2Array([p.call(-9, -1), p.call(9, -1), p.call(6, 9), p.call(-6, 9)]), ink)
			ci.draw_arc(p.call(0, -1), 7 * k, PI, TAU, 12, ink, 2.0 * k)
		"shoo":
			ci.draw_colored_polygon(PackedVector2Array([p.call(-10, 0), p.call(-1, -7), p.call(2, -1)]), ink)
			ci.draw_colored_polygon(PackedVector2Array([p.call(10, 0), p.call(1, -7), p.call(-2, -1)]), ink)
			ci.draw_circle(p.call(0, 2), 4.5 * k, ink)
			ci.draw_colored_polygon(PackedVector2Array([p.call(4, 0), p.call(9, 2), p.call(4, 3)]), ink)
		"feed":
			ci.draw_line(p.call(0, 10), p.call(0, -6), ink, 2.0 * k)
			for i in 4:
				var y := -7.0 + i * 4.0
				ci.draw_circle(p.call(-3, y), 2.2 * k, ink)
				ci.draw_circle(p.call(3, y + 1), 2.2 * k, ink)
		"milk":
			ci.draw_colored_polygon(PackedVector2Array([p.call(-7, -6), p.call(7, -6), p.call(5, 9), p.call(-5, 9)]), ink)
			ci.draw_arc(p.call(0, -6), 8 * k, PI, TAU, 12, ink, 1.6 * k)
		"weed":
			for a in [-0.7, -0.25, 0.25, 0.7]:
				ci.draw_line(p.call(0, 9), p.call(sin(a) * 11, 9 - cos(a) * 15), ink, 2.4 * k)
		"dig":
			ci.draw_line(p.call(-7, -9), p.call(3, 3), ink, 2.4 * k)
			ci.draw_colored_polygon(PackedVector2Array([p.call(0, 1), p.call(8, -3), p.call(10, 6), p.call(4, 10)]), ink)
		"mend":
			ci.draw_line(p.call(-6, 9), p.call(4, -2), ink, 2.6 * k)
			ci.draw_colored_polygon(PackedVector2Array([p.call(0, -9), p.call(10, -1), p.call(7, 3), p.call(-3, -5)]), ink)
		"shear":
			ci.draw_arc(p.call(-5, 5), 3.5 * k, 0, TAU, 12, ink, 2.0 * k)
			ci.draw_arc(p.call(5, 5), 3.5 * k, 0, TAU, 12, ink, 2.0 * k)
			ci.draw_line(p.call(-3, 2), p.call(6, -9), ink, 2.2 * k)
			ci.draw_line(p.call(3, 2), p.call(-6, -9), ink, 2.2 * k)
		_:
			ci.draw_circle(c, 4 * k, ink)


## Little leaves for how good a word is: 1 to 3, filled, the rest as outlines.
static func leaves(ci: CanvasItem, tier: int, left: Vector2, s: float, on := Color("8fc283"), off := Color("3a4038")) -> void:
	for i in 3:
		var c := left + Vector2(i * s * 1.15 + s / 2.0, 0)
		var pts := PackedVector2Array([c + Vector2(0, -s * 0.5), c + Vector2(s * 0.42, 0), c + Vector2(0, s * 0.5), c + Vector2(-s * 0.42, 0)])
		if i < tier:
			ci.draw_colored_polygon(pts, on)
		else:
			pts.append(pts[0])
			ci.draw_polyline(pts, off, 1.5)
