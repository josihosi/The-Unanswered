extends SceneTree
## Use tools/test.sh for an engine-error-aware exit status.
var main
var game
var failed := 0
var checks := 0
var suites := 0
var traces := {}

func witness(label: String, digest: String) -> void:
	check(not traces.has(label),"unique arena case "+label)
	traces[label] = digest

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
	var selected := ["Clock", "Boundary", "Art", "FirstSpells", "MovingShots", "Fields", "Control", "Descendants", "Links", "History", "Invariants", "Audience", "Advancement", "UpgradeRules", "UpgradeClock", "UpgradeOrdinals", "UpgradeRecipients", "UpgradeSelectors", "UpgradeContributions", "UpgradeChannels", "UpgradeSeedReplay", "UpgradeReceipts", "UpgradeHands", "UpgradeRoutes", "UpgradeGraph", "UpgradeView", "UpgradeRecovery", "UpgradePackets", "UpgradeLabels", "Compact", "OfferDisclosure", "Expressions", "Walls", "Choices", "Utility", "Influence", "Evidence", "Guidance", "Edits", "Trial"]
	selected.append_array(["Transactions","CastIntegrity","ProofGate","Negotiation","Movement","Consequences","Intent","Geometry","Receipts"])
	selected.append_array(["Directions","Relations","ActionFlow","ActionProbes","SpatialActions","ActionCorrections","Frames","WishFlow","WishLinks","Outline","EventFlow","IntentRepair","CausePairs","Weaving","DirectPairs","EffectFlow","Relational","EditRecovery","BossRoute","Allocation","Delivery","Periodic","Recovery"])
	var only := OS.get_cmdline_user_args()
	if not only.is_empty():
		if "Crowd" in only: selected.append("Crowd")
		if "Variety" in only: selected.append("Variety")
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
	if only.is_empty():
		for i in range(1,24):
			var prefix := "P%02d"%i
			check(traces.keys().any(func(id):return id.get_slice("/",0)==prefix),"required combat trace "+prefix)
	else:
		check(only.size()==selected.size(),"valid suite selection")
	check(suites > 0 and suites == selected.size(), "Every suite returned")
	main.queue_free()
	await process_frame
	await process_frame
	print("RESULT checks=", checks, " failures=", failed)
	quit(0 if failed == 0 else 1)
