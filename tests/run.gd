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
	for suite in ["Clock", "Boundary", "FirstSpells"]:
		var before := checks
		var test = load("res://tests/" + suite + ".gd").new()
		if await test.run(self):
			suites += 1
			print("PASS " if failed == 0 else "DONE ", suite, " · ", checks - before, " checks")
		else:
			check(false, suite + " aborted")
	check(suites == 3, "Every suite returned")
	main.queue_free()
	await process_frame
	await process_frame
	print("RESULT checks=", checks, " failures=", failed)
	quit(0 if failed == 0 else 1)
