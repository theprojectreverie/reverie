extends SceneTree
func _initialize():call_deferred("run")
func run():
 assert(OS.get_environment("REVERIE_E2E_DISABLE_LOCAL_SAVE")=="1")
 var zone=Node2D.new()
 zone.y_sort_enabled=true
 root.add_child(zone)
 current_scene=zone
 var player=load("res://scenes/characters/player.tscn").instantiate()
 zone.add_child(player)
 player.set_avatar("kael")
 player.input_enabled=false
 player.get_node("LocomotionComponent").set_physics_process(false)
 player.get_node("Camera2D").enabled=false
 var fairy=load("res://scenes/characters/components/fairy_companion.tscn").instantiate()
 player.add_child(fairy)
 var tree=load("res://scenes/world/forest_tree.tscn").instantiate()
 zone.add_child(tree)
 tree.setup("glade_tree",0,false,1.0,null)
 var cam=Camera2D.new()
 zone.add_child(cam)
 cam.make_current()
 var probe=Vector2(1000,1000)
 cam.position=probe
 cam.force_update_scroll()
 var mark=Polygon2D.new()
 mark.polygon=PackedVector2Array([Vector2(-15,-15),Vector2(15,-15),Vector2(15,15),Vector2(-15,15)])
 mark.color=Color.MAGENTA
 fairy.add_child(mark)
 var blocker=mark.duplicate()
 blocker.color=Color.GREEN
 tree.add_child(blocker)
 tree.get_node("OcclusionArea").monitoring=false
 tree.get_node("AnimationPlayer").stop()
 tree.get_node("Canopy").modulate=Color.WHITE
 # Diagnostic marks use the actual fairy and tree render hierarchy.
 for behind in [true,false]:
  tree.position=Vector2(0,0)
  player.position=Vector2(0,-60 if behind else 60)
  for i in range(3):
   await process_frame
   mark.global_position=probe
   blocker.global_position=probe
   tree.get_node("Canopy").modulate=Color.WHITE
  await RenderingServer.frame_post_draw
  var img=root.get_texture().get_image()
  var px=img.get_pixel(img.get_width()/2,img.get_height()/2)
  print("FAIRY DEPTH ", "behind" if behind else "front"," pixel=",px)
  if behind:
   if not (px.g>0.7 and px.r<0.3):
    push_error("fairy drawn over tree");quit(1);return
  else:
   if not (px.r>0.7 and px.b>0.7 and px.g<0.3):
    push_error("fairy drawn under tree in front");quit(1);return
 print("FAIRY RENDER DEPTH PASS")
 zone.queue_free()
 await process_frame
 root.get_node("AudioDirector").stop_all_audio_immediately()
 quit()

