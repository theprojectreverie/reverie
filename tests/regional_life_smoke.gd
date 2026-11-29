extends SceneTree
func _initialize():
 call_deferred("run")
func run():
 assert(OS.get_environment("REVERIE_E2E_DISABLE_LOCAL_SAVE")=="1")
 var gs=root.get_node("GameState")
 var q=gs.quest_domain
 q.flags["tutorial_complete"]=true
 var checkpoint=load("res://scripts/world/six_zone_reverie/six_zone_checkpoint.gd")
 var transfer=load("res://scripts/world/six_zone_reverie/zone_transfer_trigger.gd")
 var zones=["StandaloneVillage","StandaloneZone01","StandaloneZone02","StandaloneZone03","StandaloneZone04","StandaloneZone05","StandaloneZone06"]
 var capture="--capture" in OS.get_cmdline_user_args()
 var failures=[]
 for i in range(zones.size()):
  q.flags.erase("six_zone_checkpoint")
  transfer.pending_arrival=&"ToPreviousZone" if i>=2 else &""
  var packed=load(checkpoint.SCENES[zones[i]])
  if packed==null:
   failures.append(zones[i]+": load")
   continue
  var zone=packed.instantiate()
  root.add_child(zone)
  current_scene=zone
  for j in range(5):await physics_frame
  var life=zone.get_node("RegionalLife")
  var npc=life.get_node("Resident")
  var residents=[npc,life.get_node("Resident2"),life.get_node("Resident3")]
  var prop=life.get_node("AnimatedProp")
  var player=zone.checkpoint_player
  assert(zone.y_sort_enabled and life.y_sort_enabled and npc.get_node("Art").z_index==0)
  assert(not npc.is_in_group("world_action_targets"))
  assert(npc.get_node("Art").is_playing() and prop.get_node("Art").is_playing())
  var near=[]
  var space=zone.get_world_2d().direct_space_state
  var probe=PhysicsShapeQueryParameters2D.new()
  var circle=CircleShape2D.new()
  circle.radius=22.0
  probe.shape=circle
  probe.collision_mask=1
  for n in residents+[prop]:
   probe.transform=Transform2D(0,n.global_position)
   var solid=not space.intersect_shape(probe,1).is_empty()
   var water=player.get_node("LocomotionComponent")._water_depth_at(n.global_position)
   var inside=checkpoint.safe_position(zone,zone.to_local(n.global_position))
   print("PLACEMENT ",zones[i]," ",n.name," pos=",n.global_position," solid=",solid," water=",water," inside=",inside)
   if solid or not inside or (n in residents and water>0):failures.append(zones[i]+": "+str(n.name))
  for resident in residents:
   assert(not resident.is_in_group("world_action_targets"))
   var art=resident.get_node_or_null("Art")
   if art==null:
    art=resident.get_node("VisualPivot/Art")
    var anim=resident.get_node("AnimationPlayer")
    assert(anim.is_playing() and anim.current_animation=="breathe")
    anim.seek(anim.current_animation_length*0.5,true)
    assert(resident.get_node("VisualPivot").scale.y>1.01)
   assert(art.is_playing() and art.z_index==0)
   var reachable=false
   for dir in [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]:
    var approach=resident.global_position+dir*45.0
    var xf=player.global_transform
    xf.origin=approach
    if not checkpoint.safe_position(zone,zone.to_local(approach)):continue
    if player.get_node("LocomotionComponent")._water_depth_at(approach)>0:continue
    if player.test_move(xf,Vector2.ZERO,null,0.08,true):continue
    var hit=KinematicCollision2D.new()
    if not player.test_move(xf,resident.global_position-approach,hit):continue
    if hit.get_collider()!=resident.get_node("FootBody"):continue
    player.global_position=approach
    reachable=true
    break
   if not reachable:
    failures.append(zones[i]+": approach "+str(resident.name))
   else:
    player.input_enabled=true
    resident.interact()
    var dialogue=zone.get_node("UI/Dialogue")
    assert(dialogue.visible and dialogue._dialogue_id==resident.dialogue_id and not player.input_enabled)
    assert(dialogue._node.has("portrait_asset") and not dialogue._target_text.is_empty())
    dialogue.close()
    assert(player.input_enabled and not dialogue.visible)
    print("DIALOGUE AND COLLISION PASS ",zones[i]," ",resident.display_name)
  if capture:
   player.input_enabled=false
   zone.get_node("UI").hide()
   player.get_node("Camera2D").enabled=false
   var cam=Camera2D.new()
   zone.add_child(cam)
   cam.global_position=(npc.global_position+prop.global_position+residents[1].global_position+residents[2].global_position)*0.25+Vector2(0,-35)
   cam.zoom=Vector2(1.5,1.5)
   cam.make_current()
   cam.force_update_scroll()
   for j in range(4):await physics_frame
   await RenderingServer.frame_post_draw
   root.get_texture().get_image().save_png(OS.get_environment("TEMP")+"/regional-placement-"+str(i)+".png")
  zone.queue_free()
  await process_frame
  await physics_frame
 print("REGIONAL AUDIT failures=",failures)
 root.get_node("AudioDirector").stop_all_audio_immediately()
 quit(0 if failures.is_empty() else 1)
