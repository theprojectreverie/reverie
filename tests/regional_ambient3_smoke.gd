extends SceneTree
func _initialize():
 call_deferred("run")
func run():
 assert(OS.get_environment("REVERIE_E2E_DISABLE_LOCAL_SAVE")=="1")
 var q=root.get_node("GameState").quest_domain
 q.flags["tutorial_complete"]=true
 var cp=load("res://scripts/world/six_zone_reverie/six_zone_checkpoint.gd")
 var tr=load("res://scripts/world/six_zone_reverie/zone_transfer_trigger.gd")
 var zones=["StandaloneVillage","StandaloneZone01","StandaloneZone02","StandaloneZone03","StandaloneZone04","StandaloneZone05","StandaloneZone06"]
 var names=[["VillageCat"],["GardenDove","RoyalBanner"],["MerchantPennant"],["FieldRabbit","FieldReeds"],["GroveFlower"],["SpectralMoth"],["TowerCurtain","TowerFlame"]]
 var counts=[1,2,1,2,1,1,2]
 var failures=[]
 var total=0
 var capture="--capture" in OS.get_cmdline_user_args()
 for i in range(zones.size()):
  q.flags.erase("six_zone_checkpoint")
  tr.pending_arrival=&"ToPreviousZone" if i>=2 else &""
  var zone=load(cp.SCENES[zones[i]]).instantiate()
  root.add_child(zone)
  current_scene=zone
  for j in range(5):await physics_frame
  var life=zone.get_node("RegionalLife")
  var player=zone.checkpoint_player
  var space=zone.get_world_2d().direct_space_state
  var probe=PhysicsShapeQueryParameters2D.new()
  var circle=CircleShape2D.new()
  circle.radius=12
  probe.shape=circle
  probe.collision_mask=1
  var center=Vector2.ZERO
  for j in range(counts[i]):
   var prop=life.get_node(names[i][j])
   var sprite=prop.get_node("Pivot/Art")
   var anim=prop.get_node_or_null("AnimationPlayer")
   assert(sprite.is_playing() and sprite.sprite_frames.get_frame_count("idle")>=2)
   if anim!=null:assert(anim.is_playing() and anim.current_animation=="ambient")
   assert(not prop.is_in_group("interactables") and not prop.is_in_group("world_action_targets"))
   probe.transform=Transform2D(0,prop.global_position)
   var valid=cp.safe_position(zone,zone.to_local(prop.global_position))
   var solid=not space.intersect_shape(probe,1).is_empty()
   if not valid or solid:failures.append(zones[i]+" "+str(prop.name))
   print("AMBIENT ",zones[i]," ",prop.name," frames=",sprite.sprite_frames.get_frame_count("idle")," clear=",not solid," inside=",valid)
   if anim!=null:anim.seek(anim.current_animation_length*0.5,true)
   center+=prop.global_position
   total+=1
  if capture:
   player.input_enabled=false
   zone.get_node("UI").hide()
   player.get_node("Camera2D").enabled=false
   var cam=Camera2D.new()
   zone.add_child(cam)
   cam.global_position=center/counts[i]+Vector2(0,-18)
   cam.zoom=Vector2(2.0,2.0)
   cam.make_current()
   cam.force_update_scroll()
   for j in range(4):await physics_frame
   await RenderingServer.frame_post_draw
   root.get_texture().get_image().save_png(OS.get_environment("TEMP")+"/ambient3-map-"+str(i)+".png")
  zone.queue_free()
  await process_frame
  await physics_frame
 print("AMBIENT AUDIT total=",total," failures=",failures)
 root.get_node("AudioDirector").stop_all_audio_immediately()
 quit(0 if failures.is_empty() else 1)
