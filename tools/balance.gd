extends SceneTree

## Plays days 1 to 8 on each difficulty with pretend players, and prints how each day went.
## godot --headless -s res://tools/balance.gd
##
## A pretend player does one job at a time, oldest first. Each takes them `think` seconds
## (finding the word and using it, give or take a third), then the farmer takes a moment to do
## it. How good their words are is a roll: `words` gives the chance of a plain, good or best
## word. Each line is the average of several runs.

const PLAYERS := {
	"slow": {"think": 14.0, "words": [0.5, 0.35, 0.15]},
	"quick": {"think": 6.0, "words": [0.1, 0.3, 0.6]},
}
const RUNS := 12


## One day for one player. Returns the farm's result.
static func play(day: int, difficulty: String, player: Dictionary, seed_value: int) -> Dictionary:
	var f := Farm.new(day, seed_value, difficulty)
	f.max_len = 8
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7 + 1
	var t := 0.0
	var free_at := 0.0
	var working := {}  # the need the player is on
	var farmer: Array = []  # [need, done_at]
	while not f.finished and t < 1200.0:
		f.tick(0.1)
		t += 0.1
		for j in farmer.duplicate():
			if t >= j[1]:
				farmer.erase(j)
				f.finish(j[0])
		if not working.is_empty() and t >= free_at:
			if f.active.has(working) and not working["busy"]:
				var ws := Words.for_kind(working["kind"], 8)
				var roll := rng.randf()
				var tier := 1 if roll < player["words"][0] else (2 if roll < player["words"][0] + player["words"][1] else 3)
				var pick: String = ws[0]
				for w in ws:
					if Words.tier(w, working["kind"]) == tier:
						pick = w
				f.start(working, pick)
				farmer.append([working, t + 1.6])
			working = {}
		if working.is_empty():
			for n in f.active:
				if not n["busy"]:
					working = n
					free_at = t + player["think"] * rng.randf_range(0.67, 1.33)
					break
	return f.result()


func _init() -> void:
	print("day  difficulty  player   done/goal  sunset  time left  late  sunflower (0-3)")
	for difficulty in ["easy", "normal", "hard"]:
		for day in range(1, 9):
			for who in PLAYERS:
				var met := 0.0
				var sets := 0
				var left := 0.0
				var late := 0.0
				var grade := 0.0
				var goal := 0
				for r in RUNS:
					var res := play(day, difficulty, PLAYERS[who], 1000 + r * 31 + day)
					met += res["met"]
					goal = res["goal"]
					sets += 1 if res["sunset"] else 0
					left += res["time_left"]
					late += res["late"]
					grade += res["grade"]
				print("%3d  %-10s  %-6s  %5.1f/%-3d  %3d%%    %5.0fs    %4.1f  %.1f" % [day, difficulty, who,
					met / RUNS, goal, 100 * sets / RUNS, left / RUNS, late / RUNS, grade / RUNS])
	quit()
