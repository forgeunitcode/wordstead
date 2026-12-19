class_name Sunflower
extends RefCounted

## The day's grade, drawn as a sunflower: 0 a seed in the soil, 1 sprout, 2 bud, 3 full bloom.
## `g` can be anything from 0 to 3, so it can grow smoothly while points come in. Used on the
## counter, the title painting, the end of the day and the level select, so it's the game's
## main picture: drawn in detail, with fine touches left out when it's small.

const NAMES := ["Nothing grew", "Sprout", "Bud", "Full bloom"]
const STEM := Color("4f8f36")
const STEM_LIGHT := Color("7cbf55")
const LEAF := Color("5fa843")
const LEAF_LIGHT := Color("86c95f")
const LEAF_VEIN := Color("3f7a2c")
const PETAL := Color("f6c33b")
const PETAL_BACK := Color("e39a26")
const PETAL_VEIN := Color("ffe08a")
const DISC := Color("4a2c16")
const DISC_RING := Color("7a4a22")
const SEED_DOT := Color("2e1a0c")
const SEED_LIGHT := Color("a8743a")
const SOIL := Color("6b4a2f")
const SOIL_DARK := Color("4f3520")
const SOIL_LIGHT := Color("8a6440")


## `base` is where the stem meets the soil, `h` the height of a full-grown flower.
static func draw(ci: CanvasItem, base: Vector2, h: float, g: float, sway := 0.0) -> void:
	g = clampf(g, 0.0, 3.0)
	var fine := h >= 90.0  # small flowers (the counter) skip the finest details
	_soil(ci, base, h, fine)
	if g <= 0.02:
		_seed(ci, base + Vector2(0, -h * 0.05), h * 0.06)
		return
	# The stem grows to a third of the height as a sprout, two thirds as a bud, full in bloom.
	var tall := h * (0.3 * minf(g, 1.0) + 0.35 * clampf(g - 1.0, 0.0, 1.0) + 0.25 * clampf(g - 2.0, 0.0, 1.0))
	var top := base + Vector2(sway * tall * 0.15, -tall)
	var bend := base.lerp(top, 0.5) + Vector2(-sway * tall * 0.08 + tall * 0.03, 0)
	var thick := maxf(2.5, h * 0.05) * (0.7 + 0.3 * minf(g / 2.0, 1.0))
	var at := func(k: float) -> Vector2: return _bez(base, bend, top, k)

	# Leaves behind the stem first, then the stem, then the leaves in front.
	var sprout := minf(g, 1.0)
	var bud := clampf(g - 1.0, 0.0, 1.0)
	var open := clampf(g - 2.0, 0.0, 1.0)
	if g > 1.0:
		_leaf(ci, at.call(0.62), h * 0.17 * bud, -1.0, -0.35, fine)
	_stem(ci, base, bend, top, thick)
	_leaf(ci, at.call(0.3), h * 0.22 * sprout, -1.0, 0.1, fine)
	_leaf(ci, at.call(0.4), h * 0.2 * sprout, 1.0, 0.0, fine)
	if g > 1.0:
		_leaf(ci, at.call(0.7), h * 0.15 * bud, 1.0, -0.25, fine)
	if g <= 1.0:
		# A sprout: two round seed leaves opening at the top of the stem.
		_cotyledons(ci, top, h * 0.09 * sprout, sway)
		return

	if open <= 0.0:
		_bud(ci, top, h * (0.055 + 0.05 * bud), bud, fine)
	else:
		_bloom(ci, top, h, open, sway, fine)


static func _bez(a: Vector2, c: Vector2, b: Vector2, t: float) -> Vector2:
	return a.lerp(c, t).lerp(c.lerp(b, t), t)


static func _soil(ci: CanvasItem, base: Vector2, h: float, fine: bool) -> void:
	var w := h * 0.28
	# A soft shadow, then the mound in two tones and a few crumbs.
	ci.draw_set_transform(base + Vector2(0, h * 0.025), 0.0, Vector2(1.0, 0.22))
	ci.draw_circle(Vector2.ZERO, w * 1.08, Color(0, 0, 0, 0.18))
	ci.draw_set_transform(Vector2.ZERO)
	var mound := PackedVector2Array()
	for i in 17:
		var a := PI + i * PI / 16.0
		mound.append(base + Vector2(cos(a) * w, sin(a) * h * 0.075 + h * 0.02))
	ci.draw_colored_polygon(mound, SOIL)
	var lit := PackedVector2Array()
	for i in 9:
		var a := PI + i * PI / 16.0
		lit.append(base + Vector2(cos(a) * w * 0.92 - w * 0.04, sin(a) * h * 0.06 + h * 0.015))
	lit.append(base + Vector2(0, h * 0.015))
	ci.draw_colored_polygon(lit, SOIL_LIGHT)
	if fine:
		for p: Vector2 in [Vector2(-0.55, 0.004), Vector2(0.4, -0.01), Vector2(0.15, 0.012), Vector2(-0.2, -0.03), Vector2(0.7, 0.01)]:
			ci.draw_circle(base + Vector2(p.x * w, p.y * h), h * 0.009, SOIL_DARK)


## A striped sunflower seed, lying in the soil.
static func _seed(ci: CanvasItem, c: Vector2, s: float) -> void:
	# A pointed oval, dark with two pale stripes, half sunk in the soil.
	var d := Vector2(cos(-0.35), sin(-0.35))
	var n := Vector2(-d.y, d.x)
	var shape := PackedVector2Array()
	for i in 16:
		var a := i * TAU / 16.0
		var along := cos(a)
		var across := sin(a) * 0.5 * (1.0 - 0.35 * maxf(0.0, along))  # narrower at the tip
		shape.append(c + d * along * s + n * across * s)
	ci.draw_colored_polygon(shape, Color("2a2a2c"))
	for k: float in [-0.22, 0.22]:
		ci.draw_line(c - d * s * 0.7 + n * s * k, c + d * s * 0.6 + n * s * k * 0.7, Color("cfc6b0"), maxf(1.0, s * 0.1))
	ci.draw_circle(c - d * s * 0.3 - n * s * 0.2, s * 0.12, Color(1, 1, 1, 0.25))
	# Soil over the lower part, so it looks planted.
	ci.draw_set_transform(c + Vector2(0, s * 0.45), 0.0, Vector2(1.0, 0.35))
	ci.draw_circle(Vector2.ZERO, s * 1.1, SOIL_LIGHT)
	ci.draw_set_transform(Vector2.ZERO)


## A tapering stem along a gentle curve, with a lighter edge where the light catches it.
static func _stem(ci: CanvasItem, a: Vector2, c: Vector2, b: Vector2, thick: float) -> void:
	var n := 10
	var prev_l := Vector2.ZERO
	var prev_r := Vector2.ZERO
	for i in n + 1:
		var t := float(i) / n
		var p := _bez(a, c, b, t)
		var d := (_bez(a, c, b, minf(1.0, t + 0.01)) - _bez(a, c, b, maxf(0.0, t - 0.01))).normalized()
		var side := Vector2(-d.y, d.x) * thick * (1.0 - 0.45 * t) / 2.0
		var l := p + side
		var r := p - side
		if i > 0:
			ci.draw_primitive(PackedVector2Array([prev_l, l, r, prev_r]), PackedColorArray([STEM, STEM, STEM, STEM]), PackedVector2Array())
			var hl := prev_l.lerp(prev_r, 0.7)
			var hl2 := l.lerp(r, 0.7)
			ci.draw_primitive(PackedVector2Array([hl, hl2, r, prev_r]), PackedColorArray([STEM_LIGHT, STEM_LIGHT, STEM_LIGHT, STEM_LIGHT]), PackedVector2Array())
		prev_l = l
		prev_r = r


## A sunflower leaf: broad and pointed, lighter on one half, with a midrib and side veins.
## `side` is -1 for left, 1 for right; `tilt` lifts or drops it.
static func _leaf(ci: CanvasItem, at: Vector2, size: float, side: float, tilt: float, fine: bool) -> void:
	if size < 3.0:
		return
	var ang := (-0.35 + tilt) if side > 0 else (PI + 0.35 - tilt)
	var d := Vector2(cos(ang), sin(ang))
	var nrm := Vector2(-d.y, d.x)
	var stalk := at + d * size * 0.18
	ci.draw_line(at, stalk, STEM, maxf(1.5, size * 0.07))
	var tip := stalk + d * size
	var upper := PackedVector2Array()
	var lower := PackedVector2Array()
	var steps := 9
	for i in steps + 1:
		var t := float(i) / steps
		var width := sin(pow(t, 0.75) * PI) * size * 0.36
		upper.append(stalk + d * size * t + nrm * width)
		lower.append(stalk + d * size * t - nrm * width * 0.92)
	# Each half is convex, so it always draws.
	var top_half := PackedVector2Array(upper)
	var bottom_half := PackedVector2Array(lower)
	bottom_half.reverse()
	ci.draw_colored_polygon(top_half, LEAF_LIGHT if side > 0 else LEAF)
	ci.draw_colored_polygon(bottom_half, LEAF if side > 0 else LEAF_LIGHT)
	ci.draw_line(stalk, tip.lerp(stalk, 0.08), LEAF_VEIN, maxf(1.0, size * 0.035))
	if fine and size > 14.0:
		for k: float in [0.3, 0.52, 0.72]:
			var p := stalk + d * size * k
			var w := sin(pow(k, 0.75) * PI) * size * 0.28
			ci.draw_line(p, p + d * size * 0.12 + nrm * w, LEAF_VEIN, 1.0)
			ci.draw_line(p, p + d * size * 0.12 - nrm * w, LEAF_VEIN, 1.0)


## The sprout's two round seed leaves.
static func _cotyledons(ci: CanvasItem, top: Vector2, s: float, sway: float) -> void:
	if s < 1.5:
		return
	for side: float in [-1.0, 1.0]:
		var c := top + Vector2(side * s * 0.75, -s * 0.15 + sway * side * s * 0.1)
		ci.draw_set_transform(c, side * -0.35, Vector2(1.0, 0.55))
		ci.draw_circle(Vector2.ZERO, s * 0.8, LEAF if side < 0 else LEAF_LIGHT)
		ci.draw_set_transform(Vector2.ZERO)
		ci.draw_line(top, c + Vector2(side * s * 0.45, 0), LEAF_VEIN, maxf(1.0, s * 0.08))


## A green bud wrapped in pointed bracts, swelling, with gold showing at the end.
static func _bud(ci: CanvasItem, c: Vector2, r: float, k: float, fine: bool) -> void:
	ci.draw_circle(c, r, Color("6faa45"))
	var n := 9 if fine else 6
	for layer in 2:
		var rr := r * (1.25 if layer == 0 else 0.95)
		var col := Color("4f8a34") if layer == 0 else Color("7fbf55")
		for i in n:
			var a := -PI / 2.0 + (i - (n - 1) / 2.0) * (PI * 1.5 / n) + layer * 0.17
			var tip := c + Vector2(cos(a), sin(a)) * rr * 1.15
			var s := Vector2(-sin(a), cos(a)) * r * 0.28
			ci.draw_primitive(PackedVector2Array([c + s, tip, c - s]), PackedColorArray([col, col, col]), PackedVector2Array())
	if k > 0.55:
		var a := (k - 0.55) / 0.45
		for i in 5:
			var ang := -PI / 2.0 + (i - 2) * 0.32
			ci.draw_circle(c + Vector2(cos(ang), sin(ang)) * r * 0.8, r * 0.22, Color(PETAL, a))
	ci.draw_circle(c + Vector2(-r * 0.3, -r * 0.35), r * 0.18, Color(1, 1, 1, 0.18))


## Full bloom: two rings of petals round a deep brown disc with seeds in spirals.
static func _bloom(ci: CanvasItem, c: Vector2, h: float, open: float, sway: float, fine: bool) -> void:
	var r := h * (0.1 + 0.04 * open)
	var spin := sway * 0.15
	# Green sepals peeking out behind.
	for i in 12:
		var a := i * TAU / 12.0 + spin + 0.13
		var s := Vector2(-sin(a), cos(a)) * r * 0.2
		var tip := c + Vector2(cos(a), sin(a)) * r * 1.35
		ci.draw_primitive(PackedVector2Array([c + s, tip, c - s]), PackedColorArray([STEM, STEM, STEM]), PackedVector2Array())
	var reach := r + h * 0.13 * open
	_petals(ci, c, r, reach * 0.95, 13, spin + 0.24, PETAL_BACK, false)
	_petals(ci, c, r, reach, 13, spin, PETAL, fine)
	# The disc: dark at the rim, warmer in the middle.
	ci.draw_circle(c, r * 1.02, Color("2e1a0c"))
	ci.draw_circle(c, r * 0.94, DISC)
	ci.draw_circle(c, r * 0.6, DISC_RING.darkened(0.25))
	ci.draw_circle(c, r * 0.32, DISC_RING)
	if fine and r > 8.0:
		# Seeds in the sunflower's own spiral: each one a golden angle on from the last.
		var count := clampi(int(r * 2.4), 30, 110)
		for i in count:
			var k := sqrt((i + 0.5) / count)
			var a := i * 2.39996 + spin
			var p := c + Vector2(cos(a), sin(a)) * r * 0.9 * k
			ci.draw_circle(p, r * 0.045 * (0.7 + 0.5 * k), SEED_DOT if i % 3 else SEED_LIGHT)
	else:
		for i in 6:
			var a := i * TAU / 6.0
			ci.draw_circle(c + Vector2(cos(a), sin(a)) * r * 0.5, r * 0.12, SEED_LIGHT)
	ci.draw_circle(c + Vector2(-r * 0.35, -r * 0.4), r * 0.16, Color(1, 1, 1, 0.1))


static func _petals(ci: CanvasItem, c: Vector2, r: float, reach: float, n: int, spin: float, col: Color, veins: bool) -> void:
	if reach - r < 1.5:
		return
	for i in n:
		var a := i * TAU / n + spin
		var d := Vector2(cos(a), sin(a))
		var nrm := Vector2(-d.y, d.x)
		var len := reach - r * 0.7
		var w := len * 0.24
		var p0 := c + d * r * 0.7
		var shape := PackedVector2Array()
		for k: float in [0.0, 0.2, 0.45, 0.7, 0.88, 1.0]:
			var ww := sin(pow(k, 0.8) * PI) * w if k < 1.0 else 0.0
			shape.append(p0 + d * len * k + nrm * ww)
		for k: float in [0.88, 0.7, 0.45, 0.2]:
			shape.append(p0 + d * len * k - nrm * sin(pow(k, 0.8) * PI) * w)
		ci.draw_colored_polygon(shape, col)
		if veins and len > 10.0:
			ci.draw_line(p0 + d * len * 0.25, p0 + d * len * 0.85, PETAL_VEIN, 1.0)


## How grown the sunflower is (0 to 3, smooth) for a score out of `goal` needs.
static func growth(score: float, goal: int) -> float:
	var k := maxf(0.0, score) / float(maxi(1, goal * 3))
	var marks := [0.0] + Farm.GRADE_AT + [1.0]
	for i in 3:
		if k < marks[i + 1]:
			return i + (k - marks[i]) / (marks[i + 1] - marks[i])
	return 3.0
