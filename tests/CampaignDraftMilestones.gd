extends Node
## Native controlled normal-campaign paid-area proof and XP boundary.
## No provider, no real player save; only explicit fixture.
const C:=preload("res://scripts/spells/SpellCompiler.gd")
const Arena:=preload("res://tests/ArenaCase.gd")
const F:=preload("res://tests/Fixtures.gd")
const Draft:=preload("res://scripts/spells/UpgradeDraft.gd")
const B:=preload("res://scripts/spells/SpellBalancer.gd")
const W:=preload("res://scripts/spells/Battlefield.gd")
const R:=preload("res://scripts/spells/SpellRuntime.gd")
const Book:=preload("res://scripts/spells/Grimoire.gd")
var checks:=0
var failures:=0
func check(ok:bool,what:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+what)
	if not ok:failures+=1
func _ready()->void:_run.call_deferred()
func ring()->Dictionary:
	var d:=F.definition([F.ring(24,8,96,4)],[F.packet([F.damage(2)])],
		[F.cast([F.launch()]),F.rule(1,"enter",F.SUBJECT,[F.apply()],2,{"each":2,"policy":"once"})],{"cooldown":120})
	d.cast.trigger="auto"
	d.style=F.STYLE
	return Arena.compile(d)
func payments(spell)->Array:
	var world:=W.new()
	world.add(1,world.caster+Vector2(76,0),1000.0)
	world.add(2,world.caster+Vector2(0,120),1000.0)
	var rt:=R.new(spell,world)
	for i in 28:rt.step()
	check(rt.stats.casts==1 and rt.fault=="" and rt.roots.is_empty(),"single automatic actual spell resolves within certified native lifetime")
	var result:Array=[1000-world.foes[1].hp,1000-world.foes[2].hp]
	rt.stop()
	return result
func _run()->void:
	if not GameManager.explicit_fidelity_test():get_tree().quit(2);return
	var compiled:=ring()
	check(compiled.has("spell"),"affordable legal auto ring fixture")
	if not compiled.has("spell"):
		print("Fixture compile diagnostic ",compiled.get("code","")," ",compiled.get("path",""))
		_done();return
	var base=compiled.spell
	var balance:=B.new()
	var report:=balance.evaluate(base)
	check(report.ok and report.samples==12 and report.damage>0,"independent actual twelve-layout native base")
	GameManager.fidelity_mode=true
	GameManager.selected_offline_practice=false
	GameManager.selected_difficulty="normal"
	GameManager.reset()
	var book=GameManager.book
	book.enter(1)
	var offer:Dictionary=book.issue(base,1,report)
	check(not offer.is_empty() and book.bind_slot(offer.id,1,false,GameManager.player_stats),"actual normal admission and free first binding")
	book.close()
	GameManager.begin_fight()
	check(GameManager.player_stats.xp_next==20,"first connected normal threshold 20")
	# Eighteen real XP is incomplete, then one native two-XP kill-equivalent
	# amount enters ordinary GameManager authority. Enemy actual death/credit
	# is independently covered in CombatBlessing.gd and telemetry.
	GameManager.add_xp(18)
	check(book.pending()==0 and GameManager.player_stats.level==1,"shrine-sized reward alone cannot purchase a hand")
	GameManager.add_xp(2)
	check(book.pending()==1 and GameManager.player_stats.level==2 and GameManager.player_stats.xp_next==34,"actual threshold issues exactly one earned credit")
	check(book.begin_combat_blessing(),"actual live earned credit becomes sole reward authority")
	var ctx:Dictionary=book.upgrade_context()
	check(Draft.campaign_milestone(ctx),"first actual normal level is milestone")
	var hand:=Draft.generate(ctx,balance)
	var cards:Array=hand.get("choices",[])
	check(cards.size()==3 and cards.map(func(c):return c.id).size()==3 and hand==Draft.generate(ctx,balance),"three deterministic stamped cards, same proofs reused")
	if cards.size()!=3:_done();return
	var unique:Dictionary={}
	for card in cards:unique[card.id]=true
	check(unique.size()==3 and cards[0].change.id>=0 and cards[1].change.field=="speed" and cards[2].change.field in ["armor","max_hp"],"one real prayer change and distinct mobility/defense choices")
	var card:Dictionary=cards[0]
	check(card.change.field=="outer" and card.before==96 and card.after==128 and card.attack_proven,"actual funded outer ring selected at milestone")
	if card.change.field!="outer":
		print("DIAGNOSTIC actual choice ",card)
		_done();return
	var old_paid:=payments(base)
	check(book.accept_choices(hand) and not book.accept_choices(hand),"one authoritative issued hand")
	check(book.choose(card.id,GameManager.player_stats) and book.pending()==0 and not book.choose(card.id,GameManager.player_stats),"actual chosen upgrade consumes exactly one credit, cannot repeat")
	var updated=book.equipped
	var later_paid:=payments(updated)
	check(old_paid==[2.0,0.0] and later_paid==[2.0,2.0],"actual near target payment preserved and wider outer target now takes real damage")
	check(updated.data.source==base.data.source and updated.data.topology==base.data.topology and updated.data.bounds.power<=updated.data.bounds.budget,"no schema/topology alteration, legal original funded budget")
	check(book.finish_combat_blessing(),"actual closure returns to combat authority")
	GameManager.add_xp(34)
	check(GameManager.player_stats.level==3 and GameManager.player_stats.xp_next==50 and book.pending()==1,"second standard threshold and one real credit")
	check(book.begin_combat_blessing() and not Draft.campaign_milestone(book.upgrade_context()),"intervening level is not a guaranteed milestone")
	book.close()
	check(GameManager.next_xp_threshold(4,50)==81 and GameManager.next_xp_threshold(5,81)==113,"normal rejoins original level four/five thresholds")
	GameManager.selected_offline_practice=true
	GameManager.reset()
	check(GameManager.player_stats.xp_next==30 and GameManager.next_xp_threshold(2,30)==42,"explicit authored practice retains historic XP thresholds")
	GameManager.selected_offline_practice=false
	GameManager.completed_maps=["cloister"] # controlled unlocked-hard fixture only
	GameManager.selected_map="cloister"
	GameManager.selected_difficulty="hard"
	GameManager.reset()
	check(GameManager.run_difficulty=="hard","actual validated Hard run selected")
	check(GameManager.player_stats.xp_next==30 and GameManager.next_xp_threshold(2,30)==42,"opt-in hard retains original XP thresholds")
	GameManager.fidelity_mode=false
	GameManager.reset()
	check(GameManager.player_stats.xp_next==30 and GameManager.next_xp_threshold(2,30)==42,"legacy XP thresholds untouched")
	_done()
func _done()->void:
	print("RESULT campaign milestone choices checks=",checks," failures=",failures)
	get_tree().quit(1 if failures else 0)
