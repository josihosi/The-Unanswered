extends "res://tests/Audience.gd"
## Read choices as a player, at the shop and on replacement.
const A := preload("res://tests/ArenaCase.gd")
const X := preload("res://tests/Expressions.gd")
const V := preload("res://tests/CompositionSamples.gd")
const Modes := preload("res://tests/Choices.gd")
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")

func _units() -> void:
	var p := F.boomerang()
	p.payloads[1].extra = 50
	p.cast.trigger = "weapon_hit"
	var marked = A.compile(p).spell
	var shared = A.compile(F.network()).spell
	var frost = A.compile(F.frost()).spell
	var slow := {"id":1,"field":"slow"}
	var one := {"id":1,"field":"damage"}
	var two := {"id":2,"field":"damage"}
	var marked_up = Compiler.compile(marked.data.source,true,{},[two]).spell
	var a := Modes.pulse(["damage"],[Modes.mode("manual")])
	var other := Modes.pulse(["damage","slow"])
	var pair = X.compose(a,[V.child("on_cast",other)]).review
	for lang in ["en","ru"]:
		Ui.language = lang
		var parts := Lines.scope(two,marked)
		t.check(Ui.trigger("weapon_hit") in parts and Ui.lang("spends 1","меток 1") in parts,"gun and mark required "+lang)
		var removed := Lines.differences(shared.data,marked_up)
		for old in [pair,marked_up]:
			var sentence := Lines.differences(shared.data,old).get_slice("\n",0)
			t.check(sentence.ends_with(".") and not sentence.ends_with(".."),"single stop after replacement "+lang)
		t.check(parts in removed and "9 → 10" in removed,"lost bonus reports actual dose and cause "+lang)
		t.check("30%" in Lines.scope(one,shared) and Lines.term("stored") in Lines.scope(one,shared),"shared total on stored victim")
		t.check(Ui.lang("half on bosses","на боссах вдвое слабее") in Lines.scope(slow,frost),"boss slow reduction")
		t.check(Ui.lang("Mode A","Режим A") in Lines.scope(one,pair) and Ui.lang("Mode B","Режим B") in Lines.scope(two,pair),
			"distinct manual choices "+lang)

func _fire() -> void:
	var prior: String = game.selected_character
	var was_large := Ui.large
	var old_lang := Ui.language
	game.selected_character = "gunner"
	for lang in ["en","ru"]:
		Ui.language = lang
		Ui.large = lang=="ru"
		await _reset_scene()
		game.add_xp(30)
		game.player_stats.materials += 500
		main._on_wave_ended()
		await _frame()
		surface = prayer.audience
		await _key(KEY_F4)
		prayer.pass_btn.grab_focus()
		await _key(KEY_ENTER)
		var stamp: Array = book.choices
		var gaps: Array = game.fire_intervals(2)
		t.check(stamp.size()==3 and gaps[0][0]=="smg" and gaps[0][1]==gaps[0][2],"exact SMG plateau")
		t.check("25%" in _labels() and "27%" in _labels() and Ui.lang("Guns only","Только оружие") in _labels() and
			Ui.lang("Same interval","пока прежний") in _labels(),"no unconditional faster fire "+lang)
		await _key(KEY_F1)
		var sell = shop.slots_grid.find_child("Sell",true,false)
		sell.grab_focus()
		await _key(KEY_ENTER)
		await _key(KEY_F4)
		t.check(book.choices==stamp and game.player_weapons.is_empty() and Ui.lang("equip or borrow","получения оружия") in _labels(),"current inventory after sale")
		await _key(KEY_F1)
		var purchase = shop.shop_weapons_grid.find_child("Purchase",true,false)
		purchase.grab_focus()
		await _key(KEY_ENTER)
		await _key(KEY_F4)
		t.check(book.choices==stamp and game.player_weapons.size()==1 and Ui.word(game.player_weapons[0].def_id) in _labels(),"recompute after purchase")
		_layout("level cards "+lang)
		surface.find_child("Choose0",true,false).grab_focus()
		await _key(KEY_ENTER)
		t.check(is_equal_approx(game.player_stats.attack_speed_pct,0.27) and book.pending()==0,"choice granted once")
		await _key(KEY_N,true)
		main._leave_fight("gameover")
	game.selected_character = prior
	Ui.language = old_lang
	Ui.large = was_large

func run(runner):
	t = runner
	main = t.main
	game = t.game
	shop = main.shop
	prayer = shop.prayer
	s = prayer.session
	book = game.book
	var lang := Ui.language
	_units()
	Ui.language = lang
	await _fire()
	return true
