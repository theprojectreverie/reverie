extends Node
func _ready() -> void:
	call_deferred("run")
func unit(id: String, spd: float) -> Combatant:
	var u := Combatant.new()
	u.uid = id
	u.def_id = id
	u.display_name = id
	u.max_hp = 500.0
	u.hp = 500.0
	u.speed = spd
	u.crit_chance = 0.0
	return u
func run() -> void:
	assert(OS.get_environment("REVERIE_E2E_DISABLE_LOCAL_SAVE") == "1")
	assert(CombatEngine.rosethorn_eligible("gerald_boss_encounter"))
	assert(CombatEngine.rosethorn_eligible("village_crimson_encounter"))
	assert(CombatEngine.rosethorn_eligible("village_nyx_encounter"))
	assert(not CombatEngine.rosethorn_eligible("tutorial_fairy_spar"))
	assert(not CombatEngine.rosethorn_eligible("corrupted_treant"))
	for enabled in [true,false]:
		for action in ["defend","end_turn"]:
			var k := unit("kael",20)
			var e := unit("boss",1)
			var other := unit("other",30)
			var engine := CombatEngine.new()
			engine.setup([other,k],[e],42,enabled)
			engine.start()
			assert(engine.current_actor() == other)
			assert(not engine.end_turn(other.combat_index).any(func(ev):return ev.type == "rosethorn_blessing"))
			assert(k.shield == 0)
			assert(engine.current_actor() == k)
			var events := engine.defend(k.combat_index) if action == "defend" else engine.end_turn(k.combat_index)
			var types := events.map(func(ev):return ev.type)
			assert(types.has("rosethorn_blessing") == enabled)
			assert(k.shield == (100 if enabled else 0))
			if enabled:
				assert(types.find("rosethorn_blessing") == 1)
				assert(types.find("shield") == 2)
				assert(types.find("turn") > 2)
				k.take_damage(100)
			engine.advance_turn()
			engine.end_turn(other.combat_index)
			assert(engine.current_actor() == k)
			assert(not engine.end_turn(k.combat_index).any(func(ev):return ev.type == "rosethorn_blessing"))
			assert(k.shield == 0)
	var k := unit("kael",30)
	var e := unit("boss",1)
	var skill_engine := CombatEngine.new()
	skill_engine.setup([k],[e],42,true)
	skill_engine.start()
	var action_events := skill_engine.execute(k.combat_index,"ember_lance",[e.combat_index])
	var action_types := action_events.map(func(ev):return ev.type)
	assert(action_types.has("action") and action_types.has("damage") and action_types.has("rosethorn_blessing"))
	assert(action_types.find("rosethorn_blessing") > action_types.find("damage"))
	assert(action_types.find("turn") > action_types.find("shield"))
	assert(k.shield == 100)
	var new_k := unit("kael",30)
	skill_engine.setup([new_k],[unit("boss",1)],42,true)
	skill_engine.start()
	assert(skill_engine.end_turn(new_k.combat_index).any(func(ev):return ev.type == "rosethorn_blessing"))
	var scene := load("res://scenes/ui/combat/components/rosethorn_blessing.tscn") as PackedScene
	assert(scene != null)
	var fairy := scene.instantiate()
	add_child(fairy)
	var sprite := fairy.get_node("Fairy") as AnimatedSprite2D
	var animation := fairy.get_node("AnimationPlayer") as AnimationPlayer
	assert(sprite.sprite_frames.get_frame_count("bless") == 9)
	assert(sprite.sprite_frames.get_frame_texture("bless",5) != null)
	sprite.play("bless")
	animation.play("bless")
	animation.seek(0.52, true)
	await get_tree().process_frame
	assert(fairy.get_node("Effect").modulate.a > 0.5)
	assert(sprite.visible)
	animation.seek(0.9, true)
	await get_tree().process_frame
	assert(fairy.get_node("Effect").modulate.a < 0.01)
	fairy.queue_free()
	print("ROSETHORN PASS: boss eligibility, once-only, post-turn order, shield, passive animation and VFX")
	get_tree().quit()
