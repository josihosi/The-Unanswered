extends SceneTree
const Book:=preload("res://scripts/spells/Grimoire.gd")
const Starter:=preload("res://scripts/spells/StarterPrayer.gd")
const Balance:=preload("res://scripts/spells/SpellBalancer.gd")
const Compiler:=preload("res://scripts/spells/SpellCompiler.gd")
const Draft:=preload("res://scripts/spells/UpgradeDraft.gd")
var failures:=0
func check(ok:bool,message:String)->void:
	print(("PASS " if ok else "FAIL ")+message)
	if not ok: failures+=1
func _initialize()->void:
	var result:=Starter.compile()
	check(result.has("spell"),"authored starter native compile")
	if not result.has("spell"):
		quit(1)
		return
	var book:=Book.new()
	book.reset(1,123)
	book.enable_loadout(true)
	book.enter(1)
	check(book.take_starter() and book.has_attack(),"free authored starter binding")
	check(book.binding_price()==0 and book.restart_visit(),"authored starter does not charge first generated prayer")
	var other:=Book.new()
	other.reset(2,123)
	other.enable_loadout(true)
	other.enter(1)
	var stats:={"materials":500,"armor":0,"max_hp":100,"hp":100,"speed":120,"attack_speed_pct":0.0}
	var balance:=Balance.new()
	var spell:Compiler.Compiled=result.spell
	var report:=balance.evaluate(spell)
	for i in 6:
		var price:int=0 if i==0 else 24+18*(i-1)
		check(other.binding_price()==price,"quoted price %d"%price)
		var offer:=other.issue(spell,i,report)
		check(not offer.is_empty(),"production proof slot %d"%(i+1))
		if offer.is_empty(): break
		var previous:int=stats.materials
		check(other.bind_slot(offer.id,i,false,stats),"bind slot %d"%(i+1))
		check(stats.materials==previous-price and other.all_spells().size()==i+1,"exact charged cost and increased slot count")
		check(not other.bind_slot(offer.id,i,false,stats),"same offer cannot be spent twice")
		check(other.restart_visit(),"additional prayer available")
	if other.all_spells().size()==6:
		check(other.select_slot(3),"choose explicit full replacement slot")
		var offer:=other.issue(spell,7,report)
		var previous:int=stats.materials
		check(not other.bind_slot(offer.id,7,false,stats) and stats.materials==previous,"unconfirmed full replacement refused")
		stats.materials=0
		check(not other.bind_slot(offer.id,7,true,stats),"unaffordable confirmation refused")
		stats.materials=previous
		check(other.bind_slot(offer.id,7,true,stats) and other.all_spells().size()==6,"confirmed replacement leaves six slots")
	other.close()
	check(other.earn_level(2),"run earns one level credit")
	other.enter(2)
	check(other.select_slot(2) and other.keep(),"select slot for upgrades")
	var draft:=Draft.generate(other.upgrade_context(),balance)
	check(draft.get("choices",[]).size()==3 and other.accept_choices(draft),"three real proven choice cards")
	if other.choices.size()==3:
		var stale_id:String=other.choices[0].id
		var stale_stamp:Array=draft.stamp
		var before:Array=other.all_spells().map(func(prayer):return prayer.data.id)
		check(other.select_slot(4) and other.settled and other.pending()==1,"settled earned pick can retarget to another prayer")
		check(other.choices.is_empty() and other.upgrade_context().stamp!=stale_stamp,"switch clears old cards and changes authority stamp")
		check(not other.accept_choices(draft) and not other.choose(stale_id,stats),"old async hand and old card rejected without spending")
		var new_draft:=Draft.generate(other.upgrade_context(),balance)
		check(new_draft.get("choices",[]).size()==3 and other.accept_choices(new_draft),"new target receives three independently proven cards")
		check(not other.choose(stale_id,stats) and other.pending()==1,"old card rejected even with a replacement hand")
		var spell_cards:Array=other.choices.filter(func(c):return c.change.id>=0)
		check(not spell_cards.is_empty(),"targeted prayer has real spell upgrade")
		if not spell_cards.is_empty():
			var card:Dictionary=spell_cards[0]
			check(other.choose(card.id,stats) and other.pending()==0,"exactly one level credit consumed")
			var after:Array=other.all_spells().map(func(prayer):return prayer.data.id)
			check(after[4]==card.next and after[4]!=before[4],"selected target only receives chosen spell upgrade")
			var unchanged:=true
			for i in before.size():
				if i!=4 and before[i]!=after[i]: unchanged=false
			check(unchanged,"all other prayer slots preserved")
			check(not other.choose(card.id,stats),"choice cannot be spent twice")
			check(not other.select_slot(2),"spent level cannot be retargeted")
	var reactive_source:Dictionary=spell.data.source.duplicate(true)
	reactive_source.cast.trigger="weapon_hit"
	var reactive:=Compiler.compile(reactive_source)
	check(reactive.has("spell"),"reactive-only prayer compiles")
	var utility_only:=Book.new()
	utility_only.reset(3,123)
	utility_only.enable_loadout(true)
	utility_only.enter(1)
	stats.materials=1000
	var reactive_report:=balance.evaluate(reactive.spell)
	for i in 5:
		var offer:=utility_only.issue(reactive.spell,i,reactive_report)
		check(not offer.is_empty() and utility_only.bind_slot(offer.id,i,false,stats),"reactive prayer without initial damage is allowed while starter slot remains")
		utility_only.restart_visit()
	var sixth:=utility_only.issue(reactive.spell,6,reactive_report)
	var wallet:int=stats.materials
	check(not utility_only.bind_slot(sixth.id,6,false,stats) and stats.materials==wallet,"final attackless slot cannot strand player or consume materials")
	check(utility_only.take_starter() and utility_only.has_attack() and utility_only.all_spells().size()==6,"free starter fills reserved sixth slot")
	utility_only.restart_visit()
	check(utility_only.select_slot(5),"select sole viable attack for replacement")
	var replace_attack:=utility_only.issue(reactive.spell,7,reactive_report)
	check(not utility_only.bind_slot(replace_attack.id,7,true,stats) and utility_only.has_attack(),"cannot replace last independent attack with only reactive spell")
	quit(1 if failures else 0)
