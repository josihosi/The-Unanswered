extends SceneTree
## Use tools/test.sh for an engine-error-aware exit status.
var main
var game
var failed := 0
var checks := 0
var suites := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, name: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("FAIL ", name)

func _run() -> void:
	game = root.get_node("GameManager")
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	var selected := ["Clock", "Boundary", "FirstSpells", "MovingShots", "Fields", "Control", "Descendants", "Links", "History", "Audience"]
	var only := OS.get_cmdline_user_args()
	if not only.is_empty():
		selected = selected.filter(func(name): return name in only)
	for suite in selected:
		var before := checks
		var script = load("res://tests/" + suite + ".gd")
		if not script or not script.can_instantiate():
			check(false, suite + " failed to load")
			continue
		var test = script.new()
		if await test.run(self):
			suites += 1
			print("PASS " if failed == 0 else "DONE ", suite, " · ", checks - before, " checks")
		else:
			check(false, suite + " aborted")
	check(suites > 0 and suites == selected.size(), "Every suite returned")
	main.queue_free()
	await process_frame
	await process_frame
	print("RESULT checks=", checks, " failures=", failed)
	quit(0 if failed == 0 else 1)
