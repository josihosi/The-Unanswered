extends "res://tests/Audience.gd"
## Real XP, queue ownership and asynchronous keyboard controls.
const Draft := preload("res://scripts/spells/UpgradeDraft.gd")
const Balance := preload("res://scripts/spells/SpellBalancer.gd")

func _ledger(earned: int, taken: int, skipped: int, lost: int, left: int) -> void:
	t.check(book.earned==earned and book.upgrades.size()==taken and book.skipped==skipped and
		book.expired==lost and book.pending()==left and taken+skipped+lost+left==earned,"earned levels fully accounted for")

func _shop() -> void:
	main._on_wave_ended()
	await _frame()
	surface = prayer.audience
	await _key(KEY_F4)

func _wait() -> bool:
	if not await Scripted.until(t,s,["upgrading"],90) or s.phase!="choosing":
		t.check(false,"earned cards missing in "+s.phase)
		return false
	t.check(book.choices.size()==3 and str(book.pending()) in _labels(),"level and remaining count visible")
	return book.choices.size()==3

func run(runner):
	t = runner
	main = t.main
	game = t.game
	shop = main.shop
	book = game.book
	prayer = shop.prayer
	s = prayer.session
	speaker = Scripted.new()
	s.configure(speaker)
	Ui.language = "en"
	seed(109)
	await _reset_scene()
	game.add_xp(29)
	await _shop()
	t.check(s.keep() and s.phase=="settled" and not s.skip() and book.choices.is_empty(),"no wave gift")
	t.check(Draft.generate(book.upgrade_context(),Balance.new()).is_empty(),"cannot generate an unearned draft")
	_ledger(0,0,0,0,0)
	await _key(KEY_N,true)
	var initial: int = game.player_stats.max_hp
	game.player_stats.hp = 30
	game.add_xp(46)
	t.check(game.player_stats.level==3 and game.player_stats.xp==3 and game.player_stats.xp_next==58,"two thresholds, remainder carried")
	t.check(game.player_stats.max_hp==initial+10 and game.player_stats.hp==50,"health and healing per threshold")
	t.check(not book.open and book.choices.is_empty() and not book.earn_level(3),"no combat cards or duplicate earnings")
	_ledger(2,0,0,0,2)
	await _shop()
	t.check("×2" in prayer.pass_btn.text and not book.earn_level(4),"queue count, no out-of-combat grant")
	prayer.pass_btn.grab_focus()
	await _key(KEY_ENTER)
	if not await _wait(): return false
	var earlier: Array = book.choices
	var old := s._make_ticket() as Dictionary
	var stale := Draft.ordinary(book.upgrade_context())
	var saved := game.player_stats.duplicate(true) as Dictionary
	await _key(KEY_F2)
	await _key(KEY_F4)
	t.check(book.choices==earlier,"no reroll on tab navigation")
	surface.find_child("Skip",true,false).grab_focus()
	await _key(KEY_ENTER)
	if not await _wait(): return false
	_ledger(2,0,1,0,1)
	t.check(not s.skip(old) and not s.choose(earlier[1].id,game.player_stats) and not book.accept_choices(stale)
		and book.choices[0].id!=earlier[0].id and saved==game.player_stats,"stale skip and choice cannot consume a newer hand")
	t.check(book.next_level()==3 and book.choices[2].change.field=="max_hp","second pending level")
	surface.find_child("Choose2",true,false).grab_focus()
	await _key(KEY_ENTER)
	t.check(s.phase=="settled" and game.player_stats.hp==52 and not s.skip(),"ordinary choice applied once")
	_ledger(2,1,1,0,0)
	await _key(KEY_N,true)
	game.add_xp(55+81)
	_ledger(4,1,1,0,2)
	Ui.language = "ru"
	await _shop()
	s.enable(true)
	speaker.plan(F.mesh())
	await _submit("A chain of web strands")
	if not await _await_offer("earned binding"): return false
	var net: int = speaker.requests
	if not s.bind(false) or not await _wait(): return false
	var index: int = book.choices.find_custom(func(c):return c.change.field=="damage")
	t.check(index>=0,"first earned damage card")
	if index<0: return false
	var first: Dictionary = book.choices[index]
	var original := book.identity() as String
	t.check(first.change.field=="damage" and first.before==3 and first.after==4,"first spell price")
	_layout("Russian first pick")
	if not await _focus_card(index): return false
	await _key(KEY_ENTER)
	_ledger(4,2,1,0,1)
	s.enable(false)
	if not await _wait(): return false
	t.check(book.identity()==first.next and original!=first.next and not s.choose(first.id,game.player_stats),"second hand spent against upgraded identity")
	t.check(not book.accept_choices(stale) and book.equipped.data.upgrades==[first.change] and not s.bind(true),"bound queue locked")
	var clock := Draft.Compiler.evolve(book.equipped,{},Draft.CLOCK)
	t.check(clock.has("spell") and book.equipped.data.cooldown==300 and clock.spell.data.cooldown==295 and
		clock.bounds.budget==78,"full cooldown reprice includes first card")
	index = book.choices.find_custom(func(c):return c.change.id>=0 and c.change!=first.change)
	t.check(index>=0,"a different earned edit on the upgraded spell")
	if index<0: return false
	var second: Dictionary = book.choices[index]
	var priced := Draft.Compiler.compile(book.equipped.data.source,true,{},[first.change,second.change])
	t.check(priced.has("spell") and priced.spell.data.id==second.next and priced.bounds.power==second.cost and
		priced.bounds.budget==second.budget,"full reprice on the second offered card")
	if not await _focus_card(index): return false
	await _key(KEY_ENTER)
	t.check(s.phase=="settled" and speaker.requests==net and book.identity()==second.next and book.equipped.data.upgrades.size()==2,"two offline picks, no provider")
	_ledger(4,3,1,0,0)
	await _key(KEY_N,true)
	t.check(main.wave_manager.magic.spell.id==second.next,"wave uses the last of two changes")
	var xp: int = game.player_stats.xp_next-game.player_stats.xp
	game.add_xp(xp)
	var preview: Dictionary = book.prepare_context()
	t.check(not preview.is_empty() and preview.stamp.is_empty() and book.upgrade_context().is_empty()
		and s.phase=="closed" and s._worker.preparing(preview),"first earned credit starts only a proof, no issue during combat")
	var token = s._worker._balance.token
	for key in ["binding","level","seed_value","visit","recent","favorite","excluded","spell","prior","upgrades"]:
		var wrong := preview.duplicate()
		wrong[key] = null
		t.check(not s._worker.preparing(wrong),"never continue checks for a different "+key)
	game.add_xp(game.player_stats.xp_next)
	t.check(preview==book.prepare_context() and s._worker.preparing(preview),"backlog leaves the next earned choice alone")
	await _shop()
	t.check(book.prepare_context().is_empty() and book.choices.is_empty() and not book.accept_choices(Draft.ordinary(preview)),
		"unconfirmed hand has no authority in the shop")
	t.check(s.keep() and s.phase=="upgrading","queued proof")
	t.check(not token.requested(),"confirming unchanged binding retains work")
	t.check(not book.accept_choices(Draft.ordinary(preview)),"unstamped warmup cannot be issued even after Keep")
	var ticket: Dictionary = s._make_ticket()
	var abandoned := Draft.ordinary(book.upgrade_context())
	await _key(KEY_N,true)
	_ledger(6,3,1,2,0)
	t.check(token.requested(),"closing before a decision cancels in-flight checks")
	t.check(not s.skip(ticket) and not book.accept_choices(abandoned) and book.identity()==second.next,"leaving expires both, keeps equipped")
	await _shop()
	t.check(s.keep() and s.phase=="settled" and book.choices.is_empty(),"no carry or free repeat")
	await _key(KEY_N,true)
	game.add_xp(game.player_stats.xp_next)
	var old_worker = s._worker._balance.token
	t.check(main._leave_fight("gameover") and old_worker.requested(),"end run stops preparation")
	_ledger(0,0,0,0,0)
	main.start_game()
	game.add_xp(game.player_stats.xp_next)
	t.check(not book.accept_choices(abandoned) and game.player_stats.level==2 and book.identity()=="","new run, old cards invalid")
	main._show_win()
	_ledger(0,0,0,0,0)
	Ui.language = "en"
	return true
