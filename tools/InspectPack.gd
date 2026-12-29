extends SceneTree
## Run outside the source tree. Only the built pack supplies game resources.
var entries := []
var bad := false
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=2 or not ProjectSettings.load_resource_pack(args[0]):
		quit(1)
		return
	_walk("res://")
	entries.sort()
	var file := FileAccess.open(args[1],FileAccess.WRITE)
	for path in entries:
		file.store_line(path)
		var lower: String = path.to_lower()
		for forbidden in ["res://tests/", "res://tools/", "res://docs/", "res://.local/", "res://.env",
				".sh", ".pem", ".key", ".log", "scriptedtransport", "fixtures.gd", "journey.gd", "showcase.gd",
				"compositionsamples.gd", "variety.gd",
				"spell-synthesis-prototype", "arena-replay", "override.cfg", "export_presets.cfg"]:
			if lower.contains(forbidden):
				printerr("Unexpected resource ",path)
				bad = true
	file.close()
	for required in ["scenes/Main.tscn","scenes/PrayerPanel.tscn","scripts/prayer/LunaAdapter.gd",
			"scripts/prayer/LunaWire.gd","scripts/prayer/DesignTools.gd","scripts/spells/SpellComposer.gd",
			"scripts/spells/SpriteLayout.gd",
			"scripts/spells/SpellRuntime.gd","assets/sprites/player.png","assets/ui/deity.png",
			"scripts/spells/MultiPrayerRuntime.gd","scripts/spells/StarterPrayer.gd",
			"scripts/campaign/MapRules.gd","scripts/campaign/MapDirector.gd","scripts/campaign/MapFloor.gd",
			"assets/sprites/player_pilgrim.png","assets/sprites/player_fateweaver.png",
			"assets/sprites/world_altar.png","assets/sprites/world_moonwell.png",
			"assets/sprites/world_furnace.png","assets/sprites/world_beacon.png",
			"assets/sprites/world_valve.png","assets/sprites/world_relic.png",
			"scripts/campaign/RealmFoe.gd","scripts/campaign/RealmBestiary.gd","scripts/campaign/EncounterPacing.gd",
			"assets/sprites/enemy_moon_wisp.png","assets/sprites/enemy_veil_acolyte.png","assets/sprites/enemy_kiln_ram.png",
			"assets/sprites/enemy_cinder_vent.png","assets/sprites/enemy_astral_watcher.png","assets/sprites/enemy_beacon_moth.png",
			"assets/sprites/player_moonward.png","assets/sprites/player_ash_courier.png","assets/sprites/player_starbound.png",
			"scripts/ui/ExitVigilDialog.gd","scripts/ui/TitleComposition.gd","scripts/ui/PrayerRitualArt.gd","scripts/ui/PrayerIconStrip.gd","scripts/ui/CombatBlessing.gd","scripts/prayer/CampaignAutomatic.gd","scripts/campaign/AtomicConfigStore.gd","scripts/campaign/CampaignProgressStore.gd","scripts/campaign/PlayerSettings.gd","scripts/campaign/RunGifts.gd","scripts/campaign/PilgrimChronicle.gd","scripts/campaign/RealmLayouts.gd","scripts/campaign/DaringVigil.gd","scripts/campaign/CampaignResonance.gd","scripts/campaign/ResonanceEventGate.gd","scripts/campaign/ResonanceView.gd","assets/icons/gift_wind_sandals.png","assets/icons/gift_iron_rosary.png",
			"assets/icons/gift_moth_silk.png","assets/icons/gift_alms_seal.png","assets/icons/gift_pilgrim_balm.png",
			"assets/icons/gift_mercy_lantern.png","assets/icons/gift_eclipse_bell.png","assets/icons/gift_amber_heart.png"]:
		if not entries.any(func(path):return path.begins_with("res://"+required)):
			printerr("Missing game resource ",required)
			bad = true
	print("Checked %d pack entries" % entries.size())
	quit(1 if bad else 0)

func _walk(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir==null:
		bad = true
		return
	dir.include_hidden = true
	dir.list_dir_begin()
	var name := dir.get_next()
	while name!="":
		if name not in [".",".."]:
			var item := path.path_join(name)
			if dir.current_is_dir(): _walk(item)
			else: entries.append(item)
		name = dir.get_next()
	dir.list_dir_end()
