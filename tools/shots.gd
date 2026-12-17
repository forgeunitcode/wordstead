extends Node

## Saves pictures of the main screens, for checking layout without a browser. Run as a scene,
## so the Vapor add-on loads as it does in the game:
## godot --path . --resolution 360x780 res://tools/shots.tscn -- <folder>
## Nothing is saved to the real progress file.

func _snap(name: String) -> void:
	for i in 90:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/" + name + ".png")


func _ready() -> void:
	var main: Control = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.data["day"] = 4
	main.data["seen_help"] = true
	main.data["difficulty"] = "normal"
	main.data["best"]["normal"] = {"1": {"grade": 3, "points": 16}, "2": {"grade": 2, "points": 12}, "3": {"grade": 1, "points": 8}}
	main.data["best"]["easy"] = {"1": {"grade": 3, "points": 18}}
	await _snap("title")
	main._show_levels()
	await _snap("levels")
	# A day under way, with a word picked up.
	main._start(4)
	while main.farm.active.size() < 2:
		main.farm.tick(0.1)
		await get_tree().process_frame
	for n in main.farm.active:
		var ws := Words.for_kind(n["kind"], 8)
		main.bank.add(ws[ws.size() - 1])
		main.bank.landed(ws[ws.size() - 1])
	main.bank.add("TEND")
	main.bank.landed("TEND")
	main._select(main.bank.words[0])
	await _snap("game")
	# The end of a day that ran out of sun.
	main._show_day_end({"day": 4, "met": 7, "goal": 12, "late": 2, "points": 16, "best": ["SOAK", "SCARE"],
		"grade": 1, "sunset": true, "time_left": 0, "harvested": 2, "eggs": 1, "new_best": true, "opened": true})
	await _snap("day_end")
	get_tree().quit()
