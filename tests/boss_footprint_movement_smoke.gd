extends SceneTree
func _initialize() -> void:
 call_deferred("run")
func run() -> void:
 assert(OS.get_environment("REVERIE_E2E_DISABLE_LOCAL_SAVE")=="1")
 var q=root.get_node("GameState").quest_domain
 for flag in ["village_gerald_defeated","mirene_local_defeated","revienna_defeated"]:
  q.flags.erase(flag)
 var cases=[
  ["res://scenes/world/village/imported_village/village_playable.tscn",[["VillageMap/GeraldBossSpawn/GeraldChallenge/Footprint/CollisionShape2D","Gerald"],["VillageMap/CrimsonEncounter/FootBody/CollisionShape2D","Crimson Witch"],["VillageMap/NyxEncounter/FootBody/CollisionShape2D","Nyx"]]],
  ["res://scenes/world/six_zone_reverie/individual_zones/zone_01_royal_gardens_standalone.tscn",[["MireneEncounter/FootBody/CollisionShape2D","Mirene"],["Zone/RoyalGardenV3Decorations/Elathra/FootprintBody/CollisionShape2D","Elathra"]]],
  ["res://scenes/world/six_zone_reverie/individual_zones/zone_05_forsaken_ruins_standalone.tscn",[["CassienRitual/CassienFootprint/CollisionPolygon2D","Cassien"]]],
  ["res://scenes/world/six_zone_reverie/individual_zones/zone_06_ruined_tower_standalone.tscn",[["ReviennaEncounter/BossFootprint/Footprint","Ravienna"]]]
 ]
 for entry in cases:
  var zone=load(entry[0]).instantiate()
  root.add_child(zone)
  current_scene=zone
  for i in range(5):await physics_frame
  var player=zone.checkpoint_player
  assert(player.collision_mask==5)
  player.input_enabled=false
  for target in entry[1]:
   var foot=zone.get_node(target[0])
   assert(not foot.disabled,target[1]+" disabled")
   var solid=foot.get_parent()
   assert(solid is StaticBody2D and player.collision_mask & solid.collision_layer)
   # Probe the actual player shape sweeping toward the boss from each cardinal direction.
   # A nearby prop may obstruct an approach; require at least two boss-specific contacts.
   var center=foot.global_position
   var player_shape=player.get_node("CollisionShape2D")
   var offset=player.global_transform.basis_xform(player_shape.position)
   for id in ["kael","lilith"]:
    player.set_avatar(id)
    assert(player.collision_mask==5)
    var contacts=0
    for dir in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
     var from=player.global_transform
     from.origin=center+dir*140-offset
     var hit=KinematicCollision2D.new()
     if player.test_move(from,-dir*140,hit) and hit.get_collider()==solid:contacts+=1
    print(target[1]," ",id," direct contacts: ",contacts)
    assert(contacts>=2,target[1]+" insufficient boss-specific movement contacts")
   if target[1]=="Mirene":
    var boss=solid.get_parent()
    boss.hide()
    await physics_frame
    await physics_frame
    assert(foot.disabled)
    boss.show()
    await physics_frame
    await physics_frame
    assert(not foot.disabled)
  zone.queue_free()
  await process_frame
  await physics_frame
 root.get_node("AudioDirector").stop_all_audio_immediately()
 print("ALL BOSS FOOTPRINT MOVEMENT QA PASS")
 quit()

