class_name Sunflower
extends RefCounted

## The day's grade, drawn as a sunflower: 0 bare soil, 1 sprout, 2 bud, 3 full bloom. `g` can be
## anything from 0 to 3, so it can grow smoothly while points come in. Used on the counter, the
## end of the day and the level select.

const NAMES := ["Nothing grew", "Sprout", "Bud", "Full bloom"]
const STEM := Color("5a9a3e")
const LEAF := Color("6fb84f")
const PETAL := Color("f6c33b")
const CENTRE := Color("6b4423")
const SOIL := Color("6b4a2f")


## `base` is where the stem meets the soil, `h` the height of a full-grown flower.
static func draw(ci: CanvasItem, base: Vector2, h: float, g: float, sway := 0.0) -> void:
	g = clampf(g, 0.0, 3.0)
	# A mound of soil, always there.
	var mound := PackedVector2Array()
	for i in 13:
		var a := PI + i * PI / 12.0
		mound.append(base + Vector2(cos(a) * h * 0.26, sin(a) * h * 0.07 + h * 0.02))
	ci.draw_colored_polygon(mound, SOIL)
	if g <= 0.02:
		ci.draw_circle(base + Vector2(0, -h * 0.03), h * 0.025, Color("e9d29a"))  # a seed
		return
	# Stem: grows to a third of the height as a sprout, two thirds as a bud, full in bloom.
	var tall := h * (0.3 * minf(g, 1.0) + 0.35 * clampf(g - 1.0, 0.0, 1.0) + 0.25 * clampf(g - 2.0, 0.0, 1.0))
	var top := base + Vector2(sway * tall * 0.15, -tall)
	var mid := base.lerp(top, 0.5) + Vector2(-sway * tall * 0.05, 0)
	ci.draw_polyline(PackedVector2Array([base, mid, top]), STEM, maxf(2.0, h * 0.045))
	# Leaves: a pair at the bottom from the start, a second pair once it's a bud.
	_leaf(ci, base.lerp(top, 0.35), h * 0.2 * minf(g, 1.0), -1.0)
	_leaf(ci, base.lerp(top, 0.45), h * 0.18 * minf(g, 1.0), 1.0)
	if g > 1.0:
		var k := clampf(g - 1.0, 0.0, 1.0)
		_leaf(ci, base.lerp(top, 0.7), h * 0.15 * k, -1.0)
		_leaf(ci, base.lerp(top, 0.78), h * 0.13 * k, 1.0)
	if g <= 1.0:
		return
	# The head: a green bud that swells, then petals open round a brown centre.
	var bud := clampf(g - 1.0, 0.0, 1.0)
	var open := clampf(g - 2.0, 0.0, 1.0)
	var r := h * (0.05 + 0.05 * bud + 0.04 * open)
	if open > 0.0:
		var n := 14
		for i in n:
			var a := i * TAU / n + 0.2
			var tip := top + Vector2(cos(a), sin(a)) * (r + h * 0.11 * open)
			var side := Vector2(-sin(a), cos(a)) * r * 0.5
			ci.draw_primitive(PackedVector2Array([top + side, tip, top - side]), PackedColorArray([PETAL, PETAL, PETAL]), PackedVector2Array())
		ci.draw_circle(top, r, CENTRE)
		for i in 6:
			var a := i * TAU / 6.0
			ci.draw_circle(top + Vector2(cos(a), sin(a)) * r * 0.5, r * 0.14, CENTRE.lightened(0.25))
	else:
		ci.draw_circle(top, r, Color("7fb34f"))
		for i in 5:
			var a := -PI / 2.0 + (i - 2) * 0.45
			ci.draw_line(top, top + Vector2(cos(a), sin(a)) * r * 1.25, Color("4f8a34"), maxf(1.0, h * 0.02))
		if bud > 0.6:
			ci.draw_circle(top + Vector2(0, -r * 0.5), r * 0.35, Color(PETAL, (bud - 0.6) * 2.0))


static func _leaf(ci: CanvasItem, at: Vector2, size: float, side: float) -> void:
	if size < 2.0:
		return
	var tip := at + Vector2(side * size, -size * 0.45)
	var bulge := Vector2(0, -size * 0.22)
	# Drawn as a plain four-cornered shape: always draws, however small.
	ci.draw_primitive(PackedVector2Array([at, at.lerp(tip, 0.5) + bulge, tip, at.lerp(tip, 0.5) - bulge * 0.4]), PackedColorArray([LEAF, LEAF, LEAF, LEAF]), PackedVector2Array())


## How grown the sunflower is (0 to 3, smooth) for a score out of `goal` needs.
static func growth(score: float, goal: int) -> float:
	var k := maxf(0.0, score) / float(maxi(1, goal * 3))
	var marks := [0.0] + Farm.GRADE_AT + [1.0]
	for i in 3:
		if k < marks[i + 1]:
			return i + (k - marks[i]) / (marks[i + 1] - marks[i])
	return 3.0
