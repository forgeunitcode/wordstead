class_name Save
extends RefCounted

## Progress, kept on this device (in a browser, in its own storage for this site).
##
## "day" is the furthest day open. "best" keeps each day's best sunflower for each difficulty:
## best[difficulty][day] = {"grade": 0-3, "points": n}.

const PATH := "user://wordstead.json"
const DIFFS := ["easy", "normal", "hard"]


static func load_data() -> Dictionary:
	var d := {"day": 1, "best": {}, "words": 0, "difficulty": "", "sound": true, "seen_help": false}
	if FileAccess.file_exists(PATH):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary:
			for k in parsed:
				d[k] = parsed[k]
	d["day"] = maxi(1, int(d["day"]))
	# Older saves had an "easier" switch instead of a difficulty.
	if not d["difficulty"] in DIFFS:
		d["difficulty"] = "easy" if d.get("show_words", false) else "normal"
	d.erase("show_words")
	if not d["best"] is Dictionary:
		d["best"] = {}
	for diff in DIFFS:
		if not d["best"].get(diff) is Dictionary:
			d["best"][diff] = {}
	# Older saves had stars (1 to 3) for each day: they become Normal sunflowers.
	if d.get("stars") is Dictionary:
		for day in d["stars"]:
			if not d["best"]["normal"].has(day):
				d["best"]["normal"][day] = {"grade": int(d["stars"][day]), "points": 0}
	d.erase("stars")
	return d


static func store(d: Dictionary) -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))
		f.close()


## The best sunflower for `day` on `diff`: -1 if it hasn't been played there.
static func grade(d: Dictionary, diff: String, day: int) -> int:
	var rec = d["best"][diff].get(str(day))
	return int(rec["grade"]) if rec is Dictionary else -1


## Keeps `result` if it beats the best so far. Returns true if it did.
static func record(d: Dictionary, diff: String, result: Dictionary) -> bool:
	var key := str(result["day"])
	var old = d["best"][diff].get(key)
	var score := int(result["points"]) - int(result["late"])
	if old is Dictionary and (int(old["grade"]) > int(result["grade"]) or (int(old["grade"]) == int(result["grade"]) and int(old["points"]) >= score)):
		return false
	d["best"][diff][key] = {"grade": int(result["grade"]), "points": score}
	return true


## How many days are in full bloom, on any difficulty.
static func blooms(d: Dictionary) -> int:
	var days := {}
	for diff in DIFFS:
		for day in d["best"][diff]:
			if int(d["best"][diff][day]["grade"]) >= 3:
				days[day] = true
	return days.size()
