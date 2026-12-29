extends "res://tests/FidelityPresentation.gd"
## Controlled integration proof of presentation. No provider, no natural
## wave-completion claim. Existing compiler, wave authority and actual
## positive/zero contact receipts are used without changing normal gameplay.
func _run()->void:
	get_tree().root.size=Vector2i(1280,720)
	var before_motion:bool=GameManager.reduced_motion
	for quiet in [false,true]:
		GameManager.reduced_motion=quiet
		await boot(quiet)
		check(is_instance_valid(main.director.minimap) and not main.director.panel.visible,"native minimap exists but defaults hidden")
		main.director.toggle_minimap();await frames()
		var geometry:Vector2=main.director.minimap.size
		check(is_equal_approx(geometry.x,geometry.y) and geometry.x>=68.0 and geometry.x<=100.0 and not main.director._map_details.visible,"native optional small map stays square "+str(geometry))
		main.director.toggle_minimap()
		GameManager.reduced_motion=quiet
		await enter_altar()
		if GameManager.game_state=="fight":
			var magic=main.wave_manager.magic
			check(magic!=null and not magic.views.is_empty(),"bound prayer owns a native view")
			if magic!=null and not magic.views.is_empty():
				var view=magic.views[0]
				check(view.reduced==quiet,"view respects reduced motion setting")
				check(not view.cues.any(func(c):return c.kind=="prayer_cast"),"no cast feedback with no target")
				var def:Dictionary=main.wave_manager.ENEMY_TYPES[0].duplicate(true)
				# Controlled durable enemy permits observing actual paid contact
				# without one-shot death hiding the short local impact effect.
				def.base_hp=100
				main.wave_manager._do_spawn(main.player.global_position+Vector2(88,0),def)
				var enemy=GameManager.enemies.values().front()
				var hp:float=enemy.hp
				var fx=main.combat_fx
				var zero:Dictionary=enemy.take_hit(0.0,true,0,0,"spell",true)
				check(zero.accepted and zero.applied==0 and enemy.hp==hp and enemy._flash==0.0 and enemy._numbers.is_empty(),"zero paid loss never creates local hit feedback")
				check(fx.marks.is_empty(),"zero native payment does not create world impact")
				var world_seen:=false
				var cast_seen:=false
				var hit_seen:=false
				for i in 200:
					await physics(1)
					if not is_instance_valid(enemy):break
					if view.cues.any(func(c):return c.kind=="prayer_cast"):cast_seen=true
					if enemy.hp<hp and enemy._flash>0.0 and enemy._numbers.has(true):hit_seen=true
					if fx.marks.any(func(row):return row.kind=="hit" and row.key==enemy.serial and row.family=="neutral"):world_seen=true
					if cast_seen and hit_seen and world_seen:break
				check(cast_seen and magic.stats.casts>0,"committed native prayer launch produces cast mark")
				check(hit_seen and GameManager.player_stats.total_damage>0,"real paid loss produces impact and number")
				check(world_seen,"actual automatic payment creates one payload-shaped world mark")
				if quiet:
					main.player.camera.offset=Vector2(3,3)
					main._update_shake(0.0)
					check(main.player.camera.offset==Vector2.ZERO and main._shake_amount==0,"reduced motion explicitly clears camera offset")
		else: check(false,"fixture must begin actual fight")
		get_tree().paused=false
		main.queue_free()
		await frames(5)
	GameManager.reduced_motion=before_motion
	Ui.large=false
	print("RESULT fidelity visual feedback checks=",checks," failures=",failures)
	get_tree().quit(1 if failures else 0)
