class_name Farm
extends RefCounted

## What's happening on the farm, without any drawing. Things happen (a crow lands, the hens
## get hungry, a bed is ready to sow) and each one becomes a "need". Any word that fits the
## need answers it (see Words), and better words do more: SOAK makes the seedlings grow twice
## as fast, SCARE keeps the crows off that bed until harvest.
##
## Answering takes two steps, so the farmer can be seen doing it: start() when the player uses
## a word (the need stops waiting), finish() when the farmer has done the job.
##
## Two timers, set by the difficulty (PACE). Every need has patience: when it runs out the need
## is "late" and costs a point, but it still waits for you. And the day itself has a length:
## when the sun sets the day ends, and you keep what you earned (the sunflower, see grade()).

signal need_added(need: Dictionary)
signal need_resolved(need: Dictionary)
signal need_late(need: Dictionary)
signal need_hint(need: Dictionary)
signal day_finished(result: Dictionary)

## Each kind of need: the line shown for it (%s is the crop), and the first day it happens.
const KINDS := {
	"sow": {"hint": "The %s bed is bare", "from": 1},
	"water": {"hint": "The %s seedlings are thirsty", "from": 1},
	"pick": {"hint": "The %s are ripe", "from": 1},
	"shoo": {"hint": "A crow is pecking the %s", "from": 1},
	"feed": {"hint": "The hens are hungry", "from": 1},
	"milk": {"hint": "Daisy the cow needs milking", "from": 2},
	"weed": {"hint": "Weeds are choking the %s", "from": 2},
	"dig": {"hint": "Mud is blocking the ditch", "from": 3},
	"mend": {"hint": "The fence is broken", "from": 3},
	"shear": {"hint": "The sheep is far too woolly", "from": 4},
}
const CROPS := ["carrot", "cabbage", "pumpkin"]
const CROPS_PLURAL := ["carrots", "cabbages", "pumpkins"]
const GROW_SECONDS := 9.0
## How long a chore stays away after it's done, by how good the word was.
const CALM_AFTER := [0.0, 6.0, 12.0, 24.0]
## Each kind of job has its own colour, used on the farm's bubbles, the cards and the bank.
const KIND_COLORS := {
	"sow": Color("c9a36a"), "water": Color("5fb3ea"), "pick": Color("f08a3c"), "shoo": Color("9a8cf0"),
	"feed": Color("f2c14b"), "milk": Color("e889a3"), "weed": Color("6cc45a"), "dig": Color("b07a4f"),
	"mend": Color("8fa3b8"), "shear": Color("e8e2d0"),
}
## What each kind of job is called on the cards.
const KIND_NAMES := {
	"sow": "SOWING", "water": "WATERING", "pick": "PICKING", "shoo": "SHOOING", "feed": "FEEDING",
	"milk": "MILKING", "weed": "WEEDING", "dig": "DIGGING", "mend": "MENDING", "shear": "SHEARING",
}
## How long things wait, by difficulty: a need's patience (seconds), and the day's length
## (seconds per need in the day's goal, plus a lead-in).
const PACE := {
	"easy": {"patience": 60.0, "per_need": 22.0, "fewer": 1, "shrink": 1.0},
	"normal": {"patience": 36.0, "per_need": 16.0, "fewer": 1, "shrink": 0.8},
	"hard": {"patience": 22.0, "per_need": 8.5, "fewer": 0, "shrink": 0.8},
}
const LEAD_IN := 8.0

var day := 1
var goal := 6  ## needs to meet to finish the day
var done := 0
var late := 0
var points := 0  ## 1 to 3 for each need met, by how good the word was
var best_words: Array = []  ## the best-word answers used today
var seconds := 0.0
var finished := false
var active: Array = []  ## the needs waiting now, oldest first
var max_active := 2
var patience := 30.0
var day_length := 120.0  ## seconds from sunrise to sunset
var time_left := 120.0
var sunset := false  ## the day ended because the sun set
## Seconds between new needs while others are waiting: a steady pace, so a slow player isn't
## swamped. When everything is done, the next one comes quickly.
var spawn_gap := 12.0
var max_len := 8  ## the grid's width: no word longer than this

## The farm itself. Each bed: stage is empty, sown, thirsty, growing or ripe.
var beds: Array = []
var ditch_blocked := false
var hens_hungry := false
var cow_full := false
var fence_broken := false
var sheep_woolly := false
var harvested := 0
var eggs := 0
var jobs := {}  ## kind -> how many of that job got done today

var rng := RandomNumberGenerator.new()
var _next_id := 1
var _spawn_in := 1.2
var _color_i := 0
var _calm := {}  ## kind -> seconds before it can happen again


func _init(day_number := 1, seed_value := 0, difficulty := "normal") -> void:
	if seed_value != 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	day = maxi(1, day_number)
	goal = mini(6 + (day - 1) * 2, 16)
	max_active = 2 if day == 1 else (3 if day <= 3 else 4)
	var pace: Dictionary = PACE.get(difficulty, PACE["normal"])
	# Needs get a little less patient as the days go on (not on easy), and easy and normal have one fewer
	# need waiting at once (normal too, from day 4).
	patience = float(pace["patience"]) * maxf(float(pace["shrink"]), 1.0 - (day - 1) * 0.04)
	max_active = maxi(2, max_active - int(pace["fewer"]))
	day_length = LEAD_IN + goal * float(pace["per_need"])
	time_left = day_length
	spawn_gap = float(pace["per_need"]) * 0.9
	for i in 3:
		# A new day starts with one bed already sown, so the first needs make sense.
		beds.append({"crop": i, "stage": "sown" if i == 0 else "empty", "growth": 0.0, "thirst_in": 1.0,
			"speed": 1.0, "guard": false, "weeds": false, "crow": false, "wilted": false})


## Moves the farm on by `delta` seconds.
func tick(delta: float) -> void:
	if finished:
		return
	seconds += delta
	time_left = maxf(0.0, time_left - delta)
	if time_left <= 0.0:
		_sunset()
		return
	for k in _calm.keys():
		_calm[k] -= delta
	for n in active:
		if n["busy"]:
			continue
		var before: float = n["left"]
		n["left"] = before - delta
		if before > n["patience"] * 0.5 and n["left"] <= n["patience"] * 0.5:
			n["reveal"] = maxi(n["reveal"], 1)
			need_hint.emit(n)
		if before > 0.0 and n["left"] <= 0.0:
			n["late"] = true
			n["reveal"] = 99
			late += 1
			_on_late(n)
			need_late.emit(n)

	for b in beds:
		if b["stage"] == "sown":
			b["thirst_in"] -= delta
			if b["thirst_in"] <= 0.0:
				b["stage"] = "thirsty"
		elif b["stage"] == "growing" and not b["weeds"] and not b["crow"]:
			b["growth"] = minf(1.0, b["growth"] + delta * b["speed"] / GROW_SECONDS)
			if b["growth"] >= 1.0:
				b["stage"] = "ripe"

	if done >= goal and active.is_empty():
		finished = true
		day_finished.emit(result())
		return

	_spawn_in -= delta
	if _spawn_in <= 0.0 and active.size() < max_active and done + active.size() < goal:
		var n := _spawn()
		if n.is_empty():
			_spawn_in = 0.5
		else:
			_spawn_in = spawn_gap * rng.randf_range(0.7, 1.1)


## The sun has set: jobs the farmer is already doing still count, then the day ends.
func _sunset() -> void:
	for n in active.duplicate():
		if n["busy"]:
			finish(n)
	sunset = true
	finished = true
	day_finished.emit(result())


## How far through the day it is, 0 at sunrise and 1 at sunset.
func daylight() -> float:
	return clampf(1.0 - time_left / maxf(1.0, day_length), 0.0, 1.0)


func result() -> Dictionary:
	return {"day": day, "met": done, "goal": goal, "late": late, "points": points, "best": best_words.duplicate(),
		"grade": grade(), "sunset": sunset, "time_left": int(time_left), "seconds": int(seconds), "harvested": harvested, "eggs": eggs, "jobs": jobs.duplicate()}


## The sunflower: 0 (nothing grew), 1 sprout, 2 bud, 3 full bloom. It grows with points: how
## many jobs were done before sunset and how good the words were, less a point per late need.
const GRADE_AT := [0.2, 0.45, 0.72]

func grade() -> int:
	return grade_for(points - late, goal)


static func grade_for(score: int, goal_count: int) -> int:
	var k := float(score) / float(maxi(1, goal_count * 3))
	var g := 0
	for at in GRADE_AT:
		if k >= at:
			g += 1
	return g


## The needs `word` could answer now, best first: [[need, tier], ...].
func fits(word: String) -> Array:
	var out: Array = []
	for n in active:
		if n["busy"]:
			continue
		var t := Words.tier(word, n["kind"])
		if t > 0:
			out.append([n, t])
	out.sort_custom(func(a, b): return a[1] > b[1])
	return out


## The player used `word` on `n`. Returns the tier (0 if it doesn't fit). The need stops
## waiting; finish() does the job once the farmer has done it.
func start(n: Dictionary, word: String) -> int:
	if not active.has(n) or n["busy"]:
		return 0
	var t := Words.tier(word, n["kind"])
	if t == 0:
		return 0
	n["busy"] = true
	n["word"] = word
	n["tier"] = t
	return t


func finish(n: Dictionary) -> void:
	if not active.has(n):
		return
	active.erase(n)
	done += 1
	jobs[n["kind"]] = int(jobs.get(n["kind"], 0)) + 1
	if active.is_empty():
		_spawn_in = minf(_spawn_in, rng.randf_range(0.8, 1.8))
	points += int(n["tier"])
	if n["tier"] == 3:
		best_words.append(n["word"])
	_resolve(n)
	need_resolved.emit(n)


## A plain word that answers `n`, for hints.
func plain_word(n: Dictionary) -> String:
	var words := Words.for_kind(n["kind"], max_len)
	return words[0] if not words.is_empty() else ""


func _kind_active(kind: String) -> bool:
	for n in active:
		if n["kind"] == kind:
			return true
	return false


## Picks something to happen, changes the farm to match, and returns the need.
func _spawn() -> Dictionary:
	var options: Array = []  # [weight, kind, bed]
	var add := func(weight: int, kind: String, bed: int) -> void:
		if KINDS[kind]["from"] <= day and not _kind_active(kind) and _calm.get(kind, 0.0) <= 0.0:
			options.append([weight, kind, bed])
	var thirsty := false
	for i in beds.size():
		var b: Dictionary = beds[i]
		match b["stage"]:
			"empty":
				add.call(3, "sow", i)
			"thirsty":
				thirsty = true
				if not ditch_blocked:
					add.call(4, "water", i)
			"ripe":
				add.call(4, "pick", i)
			"growing":
				if not b["weeds"] and not b["crow"] and not b["guard"]:
					add.call(1, "weed", i)
		if b["stage"] in ["sown", "thirsty", "growing"] and not b["crow"] and not b["weeds"] and not b["guard"]:
			add.call(1, "shoo", i)
	# The ditch only clogs when no one is waiting on water, and must be cleared before watering.
	if ditch_blocked and thirsty:
		_calm.erase("dig")
		add.call(5, "dig", -1)
	elif not ditch_blocked and not _kind_active("water"):
		add.call(1, "dig", -1)
	if not hens_hungry:
		add.call(1, "feed", -1)
	if not cow_full:
		add.call(1, "milk", -1)
	if not fence_broken:
		add.call(1, "mend", -1)
	if not sheep_woolly:
		add.call(1, "shear", -1)
	if options.is_empty():
		return {}

	var total := 0
	for o in options:
		total += o[0]
	var roll := rng.randi_range(1, total)
	var pick: Array = options[0]
	for o in options:
		roll -= o[0]
		if roll <= 0:
			pick = o
			break
	var kind: String = pick[1]
	var bed: int = pick[2]

	match kind:
		"shoo":
			beds[bed]["crow"] = true
		"weed":
			beds[bed]["weeds"] = true
		"dig":
			ditch_blocked = true
		"feed":
			hens_hungry = true
		"milk":
			cow_full = true
		"mend":
			fence_broken = true
		"shear":
			sheep_woolly = true

	var hint: String = KINDS[kind]["hint"]
	if hint.contains("%s"):
		var crop: int = beds[maxi(bed, 0)]["crop"]
		hint = hint % (CROPS[crop] if kind == "sow" or kind == "water" else CROPS_PLURAL[crop])
	var n := {
		"id": _next_id, "kind": kind, "bed": bed, "hint": hint,
		"patience": patience, "left": patience, "late": false, "reveal": 0, "busy": false,
		"word": "", "tier": 0, "color": KIND_COLORS[kind],
	}
	_next_id += 1
	_color_i += 1
	active.append(n)
	need_added.emit(n)
	return n


func _resolve(n: Dictionary) -> void:
	var bed: int = n["bed"]
	var t: int = n["tier"]
	match n["kind"]:
		"sow":
			beds[bed]["wilted"] = false
			if t == 3:
				# PLANT: seedlings planted straight in, already watered.
				beds[bed]["stage"] = "growing"
				beds[bed]["growth"] = 0.15
				beds[bed]["speed"] = 1.0
			else:
				beds[bed]["stage"] = "sown"
				beds[bed]["thirst_in"] = rng.randf_range(2.5, 5.0)
		"water":
			beds[bed]["stage"] = "growing"
			beds[bed]["growth"] = 0.0
			beds[bed]["wilted"] = false
			beds[bed]["speed"] = [1.0, 1.0, 1.4, 2.0][t]
		"pick":
			n["crop"] = beds[bed]["crop"]  # what was picked, before the bed moves on
			beds[bed]["stage"] = "empty"
			beds[bed]["growth"] = 0.0
			beds[bed]["wilted"] = false
			beds[bed]["guard"] = false
			# Next time this bed grows something else.
			beds[bed]["crop"] = (beds[bed]["crop"] + 1) % CROPS.size()
			harvested += 2 if t == 3 else 1
		"shoo":
			beds[bed]["crow"] = false
			beds[bed]["guard"] = t == 3
		"weed":
			beds[bed]["weeds"] = false
			beds[bed]["guard"] = t == 3
		"dig":
			ditch_blocked = false
		"feed":
			hens_hungry = false
			if t == 3:
				eggs += 1
		"milk":
			cow_full = false
		"mend":
			fence_broken = false
		"shear":
			sheep_woolly = false
	if n["kind"] in ["dig", "feed", "milk", "mend", "shear", "shoo", "weed"]:
		_calm[n["kind"]] = CALM_AFTER[t] * (3.0 if t == 3 and n["kind"] in ["dig", "mend"] else 1.0)


func _on_late(n: Dictionary) -> void:
	if n["bed"] >= 0 and n["kind"] in ["water", "shoo", "weed", "pick"]:
		beds[n["bed"]]["wilted"] = true
