extends SceneTree
func _initialize() -> void:
 call_deferred("run")
func run() -> void:
 assert(OS.get_environment("REVERIE_E2E_DISABLE_LOCAL_SAVE")=="1")
 var gs=root.get_node("GameState")
 var q=gs.quest_domain
 q.quests.clear()
 var journal=load("res://scenes/ui/quest_screen.tscn").instantiate()
 root.add_child(journal)
 await process_frame
 assert(journal._cards.is_empty())
 assert(q.start_quest("village_crimson_duel"))
 journal._refresh()
 assert(journal._cards.has("village_crimson_duel"))
 assert(not journal._cards.has("village_nyx_duel"))
 assert(not journal._cards.has("village_gerald_trial"))
 print("JOURNAL ACCEPTED QUEST FILTER PASS")
 journal.queue_free()
 await process_frame
 var bedroom=load("res://scenes/world/tutorial_prologue/kael_diamond_bedroom.tscn").instantiate()
 root.add_child(bedroom)
 current_scene=bedroom
 var exit=bedroom.get_node("ExitTrigger")
 exit.monitoring=false
 var shape=exit.get_child(0)
 assert(shape.global_position.y==378)
 var player=bedroom.get_node("Kael")
 player.input_enabled=false
 for i in range(3):await physics_frame
 assert(player.collision_mask==5)
 var probe=PhysicsShapeQueryParameters2D.new()
 var circle=CircleShape2D.new()
 circle.radius=9
 probe.shape=circle
 probe.collision_mask=1
 for y in range(280,380,10):
  probe.transform=Transform2D(0,Vector2(-5,y))
  assert(bedroom.get_world_2d().direct_space_state.intersect_shape(probe,1).is_empty(),"Door corridor blocked at "+str(y))
 print("BEDROOM EXIT THRESHOLD AND CENTER CORRIDOR PASS")
 var fairy=load("res://scenes/characters/components/fairy_companion.tscn").instantiate()
 player.add_child(fairy)
 await process_frame
 await process_frame
 var before=fairy.global_position
 player.position.x+=30
 await process_frame
 assert(fairy.global_position.distance_to(before)<30)
 assert(fairy.global_position.distance_to(player.to_global(Vector2(51,-85)))<50)
 print("FAIRY FOLLOW SMOOTHING PASS")
 bedroom.queue_free()
 await process_frame
 var village=load("res://scenes/world/village/imported_village/village_playable.tscn").instantiate()
 root.add_child(village)
 current_scene=village
 for i in range(5):await physics_frame
 var rival=village.get_node("VillageMap/CrimsonEncounter")
 var feet=rival.get_node("FootBody/CollisionShape2D")
 var body=feet.get_parent()
 assert(rival.visible and not feet.disabled and body.collision_layer==4)
 probe.collision_mask=4
 probe.transform=Transform2D(0,feet.global_position)
 assert(not village.get_world_2d().direct_space_state.intersect_shape(probe,1).is_empty())
 print("VILLAGE NPC PHYSICAL FEET PASS")
 village.queue_free()
 await process_frame
 var field=load("res://scenes/ui/battlefield.tscn").instantiate()
 field.arena_id="tutorial_fairy_spar"
 root.add_child(field)
 field.size=Vector2(1000,450)
 var cf=load("res://scripts/combat/combat_factory.gd")
 field.setup(cf.player_units(),cf.enemy_units("tutorial_fairy_spar"))
 await process_frame
 var caster
 for actor in field.actors():
  if actor.unit.def_id=="fairy_spar":caster=actor
 assert(caster!=null and "spar_crystal_bind" in caster.unit.skills)
 caster.play_fairy_action("spar_crystal_bind")
 assert(caster.fairy_art.animation==&"crystal_bolt")
 assert(caster.fairy_action_duration("spar_crystal_bind")>0.0)
 print("CRYSTAL BIND PRESENTATION PASS")
 field.queue_free()
 await process_frame
 root.get_node("AudioDirector").stop_all_audio_immediately()
 print("PLAYTEST NOTES QA PASS")
 quit()

