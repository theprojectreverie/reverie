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
 var failures=[]
 for i in range(zones.size()):
  q.flags.erase("six_zone_checkpoint")
  tr.pending_arrival=&"ToPreviousZone" if i>=2 else &""
  var zone=load(cp.SCENES[zones[i]]).instantiate()
  root.add_child(zone)
  current_scene=zone
  for j in range(5):await physics_frame
  var player=zone.checkpoint_player
  var life=zone.get_node("RegionalLife")
  var residents=[life.get_node("Resident"),life.get_node("Resident2"),life.get_node("Resident3")]
  player.global_position=life.get_node("AnimatedProp").global_position+Vector2(0,500)
  player.input_enabled=true
  var seen={}
  for n in residents:
   n._pause=0
   seen[n.name]=[false,false,false]
   assert(n._art.sprite_frames.get_frame_count("walk")>=2)
  for f in range(360):
   await physics_frame
   for n in residents:
    if n._art.animation==&"walk":
     var entry=seen[n.name]
     if n._art.flip_h:entry[1]=true
     else:entry[0]=true
     if n._art.frame>0:entry[2]=true
     assert(n._feet.global_position.distance_to(n.global_position)<0.1)
     assert(n.global_position.distance_to(n._home)<=n.patrol_distance+0.5)
  for n in residents:
   var entry=seen[n.name]
   if not (entry[0] and entry[1] and entry[2]):
    failures.append(zones[i]+" "+str(n.display_name)+" "+str(entry))
   player.global_position=n.global_position+Vector2(0,50)
   var before=n.global_position
   for f in range(5):await physics_frame
   assert(n.global_position.distance_to(before)<0.1)
   assert(n._art.animation==&"idle")
   print("WALK ",zones[i]," ",n.display_name," ",entry)
  zone.queue_free()
  await process_frame
  await physics_frame
 print("WALK AUDIT failures=",failures)
 root.get_node("AudioDirector").stop_all_audio_immediately()
 quit(0 if failures.is_empty() else 1)
