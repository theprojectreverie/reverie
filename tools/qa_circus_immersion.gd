extends SceneTree
func _initialize() -> void:
 call_deferred("run")
func run() -> void:
 var w := (load("res://scenes/world/act2/zone_02_circus_draft.tscn") as PackedScene).instantiate() as Node2D
 root.add_child(w)
 var p := w.get_node("Player") as CharacterBody2D
 var ui = w.get_node("CircusInteractionUI")
 var fail := 0
 for i in range(10): await physics_frame
 for a in w.get_node("CircusAudio").get_children():
  var valid: bool = a.playing and a.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD
  print("AUDIO ",a.name," ",valid," range=",a.max_distance)
  if not valid:fail+=1
 var home := {}
 for n in ["Ringmaster","FortuneSeer","PuppetKeeper"]:
  home[n]=w.get_node("CircusResidents/"+n).position
 await create_timer(3.0).timeout
 for n in home:
  var moved: float = w.get_node("CircusResidents/"+n).position.distance_to(home[n])
  print("PATROL ",n," moved=",moved)
  if moved<5:fail+=1
 var state := w.get_world_2d().direct_space_state
 var q := PhysicsShapeQueryParameters2D.new()
 var shape := CircleShape2D.new()
 shape.radius=13
 q.shape=shape
 q.collision_mask=5
 for n in ["PlayBell","PlayMemory","ReadPlaybill","ReadLedger","ReadMirror"]:
  var target := w.get_node("CircusResidents/"+n) as Interactable
  var found := false
  for r in [35.0,50.0,65.0]:
   for i in range(16):
    var spot: Vector2 = target.global_position+Vector2.from_angle(TAU*i/16)*r
    q.transform=Transform2D(0,spot)
    if not state.intersect_shape(q,1).is_empty():continue
    p.global_position=spot
    p.reset_physics_interpolation()
    p.interaction_component.refresh_nearest()
    if p.interaction_component.get_current()==target:
     found=true
     break
   if found:break
  if not found:
   print("TARGET unreachable ",n)
   fail+=1
   continue
  p.try_interact()
  await process_frame
  var opened: bool = not p.input_enabled and (ui.game.visible if n.begins_with("Play") else ui.dialogue.visible)
  print("TARGET ",n," opened=",opened)
  if not opened:fail+=1
  if n=="PlayBell":
   for i in range(3):
    ui.meter.value=50
    ui._hit()
   var win: bool = ui.score==3 and not ui.running
   print("TIMING win=",win)
   if not win:fail+=1
   ui._start_round()
   for i in range(3):
    ui.meter.value=20
    ui._hit()
   var loss: bool = ui.score==0 and not ui.running
   print("TIMING miss=",loss)
   if not loss:fail+=1
   ui._close_game()
  elif n=="PlayMemory":
   await create_timer(4.2).timeout
   for i in ui.sequence:ui._choose(i)
   var win: bool = ui.entered==4 and not ui.running
   print("MEMORY win=",win)
   if not win:fail+=1
   ui._start_round()
   await create_timer(4.2).timeout
   ui._choose((ui.sequence[0]+1)%3)
   var loss: bool = ui.entered==0 and not ui.running
   print("MEMORY miss=",loss)
   if not loss:fail+=1
   ui._close_game()
  else:ui.dialogue.close()
  await process_frame
  if not p.input_enabled:fail+=1
 print("IMMERSION FAILURES=",fail)
 quit(0 if fail==0 else 1)


