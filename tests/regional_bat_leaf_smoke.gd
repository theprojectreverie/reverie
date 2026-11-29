extends SceneTree
func _initialize():
 call_deferred("run")
func run():
 assert(OS.get_environment("REVERIE_E2E_DISABLE_LOCAL_SAVE")=="1")
 var q=root.get_node("GameState").quest_domain
 q.flags["tutorial_complete"]=true
 var cp=load("res://scripts/world/six_zone_reverie/six_zone_checkpoint.gd")
 var tr=load("res://scripts/world/six_zone_reverie/zone_transfer_trigger.gd")
 for i in [4,5]:
  q.flags.erase("six_zone_checkpoint")
  tr.pending_arrival=&"ToPreviousZone"
  var zone=load(cp.SCENES["StandaloneZone0"+str(i)]).instantiate()
  root.add_child(zone)
  current_scene=zone
  for j in range(5):await physics_frame
  var life=zone.get_node("RegionalLife")
  for k in [1,2]:
   var group=life.get_node("FallingLeaves"+str(k))
   assert(cp.safe_position(zone,zone.to_local(group.global_position)))
   var anim=group.get_node("AnimationPlayer")
   assert(anim.is_playing() and anim.current_animation=="drift")
   anim.seek(0.0,true)
   var positions=[]
   for j in range(4):
    var leaf=group.get_node("Leaf"+str(j))
    assert(leaf.texture!=null and leaf.modulate.a<0.01)
    positions.append(leaf.position)
   anim.seek(4.0,true)
   for j in range(4):
    var leaf=group.get_node("Leaf"+str(j))
    assert(leaf.position.y>positions[j].y+30 and leaf.modulate.a>0.6)
   anim.seek(8.0,true)
   for j in range(4):assert(group.get_node("Leaf"+str(j)).modulate.a<0.01)
   anim.seek(4.0,true)
   print("LEAF PASS zone ",i," group ",k)
  if i==5:
   var bat=life.get_node("SpectralBat")
   var art=bat.get_node("Art")
   var anim=bat.get_node("AnimationPlayer")
   assert(art.is_playing() and art.sprite_frames.get_frame_count("flap")==4)
   assert(not bat.is_in_group("interactables") and not bat.is_in_group("world_action_targets"))
   assert(not bat.has_node("FootBody"))
   anim.seek(0,true)
   var p=art.position
   anim.seek(1.8,true)
   assert(art.position.distance_to(p)>15)
   print("BAT PASS: flap, hover, passive")
  if "--capture" in OS.get_cmdline_user_args():
   var player=zone.checkpoint_player
   player.input_enabled=false
   zone.get_node("UI").hide()
   player.get_node("Camera2D").enabled=false
   var cam=Camera2D.new()
   zone.add_child(cam)
   cam.global_position=Vector2(-1400,1110)
   cam.zoom=Vector2(2,2)
   cam.make_current()
   cam.force_update_scroll()
   for j in range(5):await physics_frame
   await RenderingServer.frame_post_draw
   root.get_texture().get_image().save_png(OS.get_environment("TEMP")+"/bat-leaf-zone"+str(i)+".png")
  zone.queue_free()
  await process_frame
  await physics_frame
 print("BAT AND LEAF AUDIT PASS")
 root.get_node("AudioDirector").stop_all_audio_immediately()
 quit()
