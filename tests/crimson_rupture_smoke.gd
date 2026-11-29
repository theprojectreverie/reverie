extends SceneTree
class Target extends Node2D:
 var defeated := false
 var hits := 0
 func receive_world_hit(_amount:float)->void:
  hits+=1
func _initialize()->void:
 call_deferred("run")
func run()->void:
 assert(OS.get_environment("REVERIE_E2E_DISABLE_LOCAL_SAVE")=="1")
 var zone=load("res://scenes/world/six_zone_reverie/individual_zones/zone_01_royal_gardens_standalone.tscn").instantiate()
 root.add_child(zone)
 current_scene=zone
 for i in range(5):await physics_frame
 var player=zone.checkpoint_player
 player.set_avatar("kael")
 var combat=player.get_node("WorldCombatComponent")
 var target=Target.new()
 zone.add_child(target)
 target.add_to_group("world_action_targets")
 target.global_position=player.global_position+Vector2(0,25)
 var far_target=Target.new()
 zone.add_child(far_target)
 far_target.add_to_group("world_action_targets")
 far_target.global_position=player.global_position+Vector2(110,0)
 var capture := "--capture" in OS.get_cmdline_user_args()
 if capture:
  zone.get_node("UI").hide()
  player.get_node("Camera2D").enabled=false
  var preview_camera:=Camera2D.new()
  zone.add_child(preview_camera)
  preview_camera.global_position=player.global_position+Vector2(0,-30)
  preview_camera.zoom=Vector2(2.2,2.2)
  preview_camera.make_current()
  preview_camera.force_update_scroll()
 var count=0
 for dir in [Vector2.DOWN,Vector2.RIGHT,Vector2.UP,Vector2.LEFT]:
  combat.skill_cooldown=0
  player.facing_direction=dir
  player.visual.set_move_direction(dir)
  assert(combat.try_skill())
  assert(combat.skill_pending and target.hits==count)
  await process_frame
  var animator=player.visual.animator
  var tex=player.visual.get_node("FrameSprite").texture
  assert(tex==player.visual.frame_source.frame(4,animator.direction,0))
  var wave:Node2D=null
  for i in range(55):
   await physics_frame
   wave=zone.get_node_or_null("CrimsonRuptureWave")
   if is_instance_valid(wave):break
  count+=1
  assert(is_instance_valid(wave) and target.hits==count and far_target.hits==0)
  assert(wave.get_node("Ring").texture.get_width()==192)
  assert(wave.global_position.distance_to(player.global_position)<2)
  assert(combat.skill_cooldown>3)
  if capture:
   await create_timer(0.13).timeout
   await RenderingServer.frame_post_draw
   var image:=root.get_texture().get_image()
   assert(image.save_png(OS.get_environment("TEMP")+"/crimson-rupture-render-"+str(count)+".png")==OK)
  await create_timer(0.55).timeout
  assert(not is_instance_valid(wave))
  print("CRIMSON RUPTURE DIRECTION PASS ",dir," hits=",count)
 combat.skill_cooldown=0
 assert(combat.try_skill())
 combat.receive_world_damage(1.0)
 await create_timer(0.75).timeout
 assert(target.hits==count and not zone.has_node("CrimsonRuptureWave"))
 print("CRIMSON RUPTURE FOUR DIRECTIONS, RANGE, IMPACT, CLEANUP, INTERRUPTION PASS")
 zone.queue_free()
 await process_frame
 root.get_node("AudioDirector").stop_all_audio_immediately()
 quit()

