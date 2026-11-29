extends SceneTree

func _initialize():
 call_deferred("run")
func run():
 var SYNC=load("res://scripts/online/story_village_progression_sync.gd")
 assert(OS.get_environment("REVERIE_E2E_DISABLE_LOCAL_SAVE")=="1")
 assert(SYNC.use_public_solo(true,true,false,false))
 assert(not SYNC.use_public_solo(false,true,false,false))
 assert(not SYNC.use_public_solo(true,false,false,false))
 assert(not SYNC.use_public_solo(true,true,true,false))
 assert(not SYNC.use_public_solo(true,true,false,true))
 var sync=SYNC.new()
 root.add_child(sync)
 sync._owner="qa-owner"
 var states=[]
 var q=root.get_node("GameState").quest_domain
 q.flags.erase("village_recruit_dialogue_qa-owner_village_crimson_encounter")
 for i in range(SYNC.QUESTS.size()):
  states.append({"quest":SYNC.QUESTS[i],"state":"complete" if i<3 else "active" if i==3 else "not_started","progress":1 if i==1 else 0,"total":0 if i in [0,2] else 1})
 var snapshot={"ok":true,"playerId":"qa-owner","wins":["village_crimson_encounter"],"recruitedGroups":[],"quests":states}
 assert(sync.apply_status(snapshot))
 assert(sync.party_ids()==["kael"])
 assert(not sync.ready_for_group("village_nyx_encounter","village_nyx_duel"))
 snapshot.recruitedGroups=["village_crimson_encounter"]
 assert(sync.apply_status(snapshot))
 assert(sync.party_ids()==["kael","crimson_witch_legendary"])
 assert(sync.ready_for_group("village_nyx_encounter","village_nyx_duel"))
 assert(not sync.ready_for_group("village_crimson_encounter","village_crimson_duel"))
 var wrong=snapshot.duplicate(true)
 wrong.playerId="other"
 assert(not sync.apply_status(wrong))
 assert(sync.party_ids()==["kael","crimson_witch_legendary"])
 sync._fresh=false
 assert(not sync.ready_for_group("village_crownling_1","village_clear_ruins"))
 assert(sync.party_ids()==["kael"])
 print("PUBLIC SOLO SELECTION, VERIFIED PARTY PROJECTION, ACCOUNT SCOPE AND STALE STATUS PASS")
 sync.queue_free()
 await process_frame
 quit(0)