class_name Board
extends RefCounted

## The letter grid, without any drawing. It knows which words are hidden where, puts new
## words in as the farm needs them, and refills the letters of a word once it's found, so
## the same grid keeps going all day.

## Filler letters, weighted roughly like English so the grid looks like words could hide
## anywhere. No J, Q, X or Z: they stand out too much.
const FILL := "EEEEEEEAAAAARRRRIIIIOOOOOTTTTNNNNSSSSLLLLCCCUUUDDDPPMMHHGGBBFFYWKV"

const RIGHT := Vector2i(1, 0)
const DOWN := Vector2i(0, 1)
const DOWN_RIGHT := Vector2i(1, 1)
const UP_RIGHT := Vector2i(1, -1)
const ALL_DIRS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1),
	Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1), Vector2i(-1, 1),
]

var cols := 8
var rows := 8
var letters := PackedStringArray()
## word -> Array of the cells (Vector2i) it sits in, first letter first.
var placed := {}
var rng := RandomNumberGenerator.new()


func _init(c := 8, r := 8, seed_value := 0) -> void:
	cols = c
	rows = r
	if seed_value != 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	letters.resize(cols * rows)
	for i in letters.size():
		letters[i] = _filler()


## Which directions words may run on a given day: easy at first, everything later.
static func dirs_for_day(day: int) -> Array[Vector2i]:
	if day <= 1:
		return [RIGHT, DOWN]
	if day == 2:
		return [RIGHT, DOWN, DOWN_RIGHT]
	if day == 3:
		return [RIGHT, DOWN, DOWN_RIGHT, UP_RIGHT]
	return ALL_DIRS


func inside(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < cols and p.y < rows


func at(p: Vector2i) -> String:
	return letters[p.y * cols + p.x]


func _put(p: Vector2i, letter: String) -> void:
	letters[p.y * cols + p.x] = letter


func _filler() -> String:
	return FILL[rng.randi_range(0, FILL.length() - 1)]


## Every cell a hidden word needs, with the letter it needs there.
func _claimed(except := "") -> Dictionary:
	var out := {}
	for w in placed:
		if w == except:
			continue
		var cells: Array = placed[w]
		for i in cells.size():
			out[cells[i]] = w[i]
	return out


## Hides `word` somewhere it fits without breaking another hidden word (it may share a
## letter with one, crossword style). Returns the cells whose letters changed, or null if
## there's no room.
func place(word: String, dirs: Array[Vector2i]):
	if placed.has(word):
		return []
	var claimed := _claimed()
	var options: Array = []
	for y in rows:
		for x in cols:
			for d in dirs:
				var cells := _cells_for(Vector2i(x, y), d, word.length())
				if cells.is_empty():
					continue
				var ok := true
				var shared := 0
				for i in cells.size():
					if claimed.has(cells[i]):
						if claimed[cells[i]] != word[i]:
							ok = false
							break
						shared += 1
				if ok:
					options.append({"cells": cells, "shared": shared})
	if options.is_empty():
		return null
	var pick: Dictionary = options[rng.randi_range(0, options.size() - 1)]
	var changed: Array = []
	var cells: Array = pick["cells"]
	for i in cells.size():
		if at(cells[i]) != word[i]:
			_put(cells[i], word[i])
			changed.append(cells[i])
	placed[word] = cells
	return changed


## Forgets a hidden word and refills its letters (except ones another hidden word still
## uses). Returns the cells that got new letters.
func remove(word: String) -> Array:
	if not placed.has(word):
		return []
	var cells: Array = placed[word]
	placed.erase(word)
	var claimed := _claimed()
	var changed: Array = []
	for c in cells:
		if claimed.has(c):
			continue
		var old := at(c)
		var fresh := _filler()
		for _i in 4:
			if fresh != old:
				break
			fresh = _filler()
		_put(c, fresh)
		changed.append(c)
	return changed


## Starts over: new letters everywhere, and `words` hidden again. Returns every cell.
## Used when a new word can't find room.
func reshuffle(words: Array, dirs: Array[Vector2i]) -> Array:
	for _attempt in 30:
		placed.clear()
		for i in letters.size():
			letters[i] = _filler()
		var ok := true
		# Longest first: they're the hardest to fit.
		var order := words.duplicate()
		order.sort_custom(func(a, b): return a.length() > b.length())
		for w in order:
			if place(w, dirs) == null:
				ok = false
				break
		if ok:
			break
	var all: Array = []
	for y in rows:
		for x in cols:
			all.append(Vector2i(x, y))
	return all


func _cells_for(start: Vector2i, d: Vector2i, n: int) -> Array:
	var end := start + d * (n - 1)
	if not inside(start) or not inside(end):
		return []
	var out: Array = []
	for i in n:
		out.append(start + d * i)
	return out


## The letters along `cells`, in order.
func read(cells: Array) -> String:
	var s := ""
	for c in cells:
		s += at(c)
	return s


## The straight line from `a` towards `b`, snapped to the nearest of the eight directions
## and kept inside the grid. This is what a finger swipe selects.
func line(a: Vector2i, b: Vector2i) -> Array:
	var d := b - a
	if d == Vector2i.ZERO:
		return [a]
	var k := roundi(atan2(float(d.y), float(d.x)) / (PI / 4.0))
	var step := Vector2i(roundi(cos(k * PI / 4.0)), roundi(sin(k * PI / 4.0)))
	var n := maxi(absi(d.x), absi(d.y))
	var out: Array = [a]
	for i in range(1, n + 1):
		var p := a + step * i
		if not inside(p):
			break
		out.append(p)
	return out


## True if `word` can be read anywhere in the grid in any of `dirs` (for tests).
func contains(word: String, dirs: Array[Vector2i] = ALL_DIRS) -> bool:
	for y in rows:
		for x in cols:
			for d in dirs:
				var cells := _cells_for(Vector2i(x, y), d, word.length())
				if not cells.is_empty() and read(cells) == word:
					return true
	return false


## New letters for `cells`, except where a hidden word still needs its letter. Returns the
## cells that changed.
func refill(cells: Array) -> Array:
	var claimed := _claimed()
	var changed: Array = []
	for c in cells:
		if claimed.has(c):
			continue
		var old := at(c)
		var fresh := _filler()
		for _i in 4:
			if fresh != old:
				break
			fresh = _filler()
		_put(c, fresh)
		changed.append(c)
	return changed
