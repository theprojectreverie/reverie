extends SceneTree
func _initialize() -> void:
 call_deferred("run")
func run() -> void:
 assert(OS.get_environment("REVERIE_E2E_DISABLE_LOCAL_SAVE")=="1")
 var bedroom=load("res://scenes/world/tutorial_prologue/kael_diamond_bedroom.tscn").instantiate()
 root.add_child(bedroom)
 current_scene=bedroom
 await process_frame
 var marker=bedroom.get_node("TutorialGuideArrow")
 marker._process(0.0)
 assert(marker.visible)
 assert(marker.global_position.is_equal_approx(bedroom.get_node("ExitTrigger").get_child(0).global_position))
 bedroom.get_node("Kael").input_enabled=false
 marker._process(0.0)
 assert(not marker.visible)
 bedroom.queue_free()
 await process_frame
 var training=load("res://scenes/world/tutorial_prologue/training_ground_v02.tscn").instantiate()
 root.add_child(training)
 current_scene=training
 await process_frame
 marker=training.get_node("TutorialGuideArrow")
 marker._process(0.0)
 assert(not marker.visible)
 training.dialogue_stage=""
 training.dialogue.hide()
 training.player.input_enabled=true
 marker._process(0.0)
 assert(marker.visible and marker.global_position.is_equal_approx(training.get_node("CompanionNPC").global_position))
 training.practice_ready=true
 marker._process(0.0)
 assert(marker.global_position.is_equal_approx(training.dummy.global_position))
 training.dummy_complete=true
 marker._process(0.0)
 assert(marker.global_position.is_equal_approx(training.get_node("CompanionNPC").global_position))
 # Offscreen target indicator remains inside the viewport and rotates toward the target.
 marker.global_position=training.player.global_position+Vector2(10000,0)
 marker._animate_nodes()
 var arrow=marker.get_node("GuideArrow")
 assert(root.get_visible_rect().has_point(arrow.get_global_transform_with_canvas().origin))
 assert(absf(arrow.rotation)>0.5)
 training.queue_free()
 await process_frame
 var gs=root.get_node("GameState")
 gs.quest_domain.flags["tutorial_complete"]=true
 gs.quest_domain.flags.erase("village_gerald_defeated")
 gs.quest_domain.flags.erase("village_encounter_won_village_crimson_encounter")
 gs.quest_domain.flags.erase("village_encounter_won_village_nyx_encounter")
 gs.quest_domain.quests.clear()
 var village=load("res://scenes/world/village/imported_village/village_playable.tscn").instantiate()
 root.add_child(village)
 current_scene=village
 for i in range(5):await physics_frame
 var nav=load("res://scripts/world/six_zone_reverie/chapter_navigation.gd")
 var guidance=nav.resolve(village)
 assert(guidance.get("valid",false) and guidance.quest_id=="village_crimson_duel")
 assert(guidance.position==village.get_node("VillageMap/CrimsonEncounter").global_position)
 village.get_node("UI/HUD").refresh_quest()
 marker=village.get_node("ChapterQuestBeacon")
 marker._process(0.0)
 assert(marker.visible and marker.global_position==guidance.position)
 village.checkpoint_player.input_enabled=false
 marker._process(0.0)
 assert(not marker.visible)
 print("GUIDE ARROW PASS: bedroom exit, tutorial targets, offscreen guidance, village priority, input lock")
 village.queue_free()
 await process_frame
 root.get_node("AudioDirector").stop_all_audio_immediately()
 quit()
