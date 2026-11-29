extends SceneTree
func _initialize():
 call_deferred("run")
func run():
 assert(OS.get_environment("REVERIE_E2E_DISABLE_LOCAL_SAVE")=="1")
 var planner=load("res://scripts/world/quest_guide_route.gd")
 var fixture=Node2D.new()
 root.add_child(fixture)
 current_scene=fixture
 var body=CharacterBody2D.new()
 body.collision_layer=2
 body.collision_mask=1
 var feet=CollisionShape2D.new()
 var circle=CircleShape2D.new()
 circle.radius=9
 feet.shape=circle
 body.add_child(feet)
 fixture.add_child(body)
 var wall=StaticBody2D.new()
 wall.collision_layer=1
 var shape=CollisionShape2D.new()
 var box=RectangleShape2D.new()
 box.size=Vector2(32,240)
 shape.shape=box
 wall.add_child(shape)
 fixture.add_child(wall)
 body.position=Vector2(-128,0)
 await physics_frame
 await physics_frame
 var route=planner.new()
 var target=Vector2(128,0)
 var result={}
 assert(not route._clear_motion(body,body.position,target))
 for i in range(100):
  result=route.update(body,target,0.0)
  if result.get("valid",false):break
  await physics_frame
 assert(result.get("valid",false) and not result.direct)
 assert(route._clear_motion(body,body.position,result.position))
 var last=body.position
 var max_y=0.0
 for pt in route.path:
  assert(route._clear_motion(body,last,pt))
  max_y=maxf(max_y,absf(pt.y))
  last=pt
 assert(max_y>125.0 and last.distance_to(target)<0.1)
 print("DETOUR PASS: wall avoided; all route segments clear")
 fixture.queue_free()
 await process_frame
 var gs=root.get_node("GameState")
 var q=gs.quest_domain
 q.flags["tutorial_complete"]=true
 q.flags.erase("chapter_tracking_paused")
 q.flags.erase("chapter_manual_quest")
 q.flags.erase("six_zone_checkpoint")
 for key in q.flags.keys():
  if str(key).begins_with("village_encounter_won_") or str(key).begins_with("village_recruited_") or key in ["village_gerald_defeated","village_gerald_backstory_pending","mirene_local_defeated","revienna_defeated","ravienna_ending_seen"]:
   q.flags.erase(key)
 q.quests.clear()
 var paths=load("res://scripts/world/six_zone_reverie/six_zone_checkpoint.gd").SCENES
 var transfer=load("res://scripts/world/six_zone_reverie/zone_transfer_trigger.gd")
 var zones=["StandaloneVillage","StandaloneZone01","StandaloneZone02","StandaloneZone03","StandaloneZone04","StandaloneZone05","StandaloneZone06"]
 var ids=["village_crimson_duel","elathra_first_audience","royal_gate_patrol","willow_crossing","elderwood_relics","cassien_resurrection","ravienna_finale"]
 var nav=load("res://scripts/world/six_zone_reverie/chapter_navigation.gd")
 var failures=[]
 var capture="--capture" in OS.get_cmdline_user_args()
 for i in range(zones.size()):
  transfer.pending_arrival=&"ToPreviousZone" if i>=2 else &""
  q.flags.erase("six_zone_checkpoint")
  if i in [2,3,4,5] and q.quest_state(ids[i])=="not_started":q.start_quest(ids[i])
  var zone=load(paths[zones[i]]).instantiate()
  root.add_child(zone)
  current_scene=zone
  for j in range(6):await physics_frame
  var player=zone.checkpoint_player
  var hud=zone.get_node("UI/HUD")
  hud.refresh_quest()
  var guide=nav.resolve(zone)
  if not guide.get("valid",false):
   print("NO OBJECTIVE ",zone.name," ",guide)
   failures.append(zones[i]+": objective")
  else:
   var marker=zone.get_node("ChapterQuestBeacon")
   var ready=false
   for f in range(240):
    marker._process(0.016)
    if marker.visible:
     ready=true
     break
    await process_frame
   if ready:
    var at=player.global_position
    if marker._route_active:
     assert(marker._route._clear_motion(player,at,marker._route_position))
     for pt in marker._route.path:
      assert(marker._route._clear_motion(player,at,pt))
      at=pt
    var arrow=marker.get_node("GuideArrow")
    var viewport=root.get_visible_rect().size
    var portrait=viewport.x/viewport.y<0.85
    var low=Vector2(90,300) if portrait else Vector2(230,100)
    var high=Vector2(240,380) if portrait else Vector2(260,110)
    var screen=arrow.get_global_transform_with_canvas().origin
    assert(screen.x>=low.x-1 and screen.y>=low.y-1 and screen.x<=viewport.x-high.x+1 and screen.y<=viewport.y-high.y+1)
    assert(absf(arrow.get_global_transform_with_canvas().get_scale().y-(1.65 if portrait else 1.10))<0.05)
    print("ZONE PASS ",zone.name," target=",guide.get("text")," direct=",not marker._route_active," viewport=",root.get_visible_rect().size)
    if capture:
     await RenderingServer.frame_post_draw
     var suffix="portrait" if root.get_visible_rect().size.y>root.get_visible_rect().size.x else "landscape"
     root.get_texture().get_image().save_png(OS.get_environment("TEMP")+"/guide-"+suffix+"-"+str(i)+".png")
   else:
    print("NO ROUTE ",zone.name," from=",player.global_position," target=",guide.position," failed=",marker._route.failed)
    failures.append(zones[i]+": route")
  zone.queue_free()
  await process_frame
  await physics_frame
 print("ZONE ROUTE AUDIT failures=",failures)
 root.get_node("AudioDirector").stop_all_audio_immediately()
 quit(0 if failures.is_empty() else 1)
