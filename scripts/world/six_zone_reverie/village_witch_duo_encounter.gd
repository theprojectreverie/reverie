extends Interactable
## One authored, non-respawning village story encounter. Rewards stay in the existing combat pipeline.
@export var group_id: String
@export var quest_id: String
@export var requires_quest: String
@export var recruit_id: String
@export var label_text: String
var engaged := false
var defeated := false
var _recruiting := false
var _battle_ready := false
const FIRST_RECRUIT := "village_crimson_duel"
const SECOND_RECRUIT := "village_nyx_duel"
const FINAL_QUEST := "village_gerald_trial"

func _ready() -> void:
	super._ready()
	prompt = "Challenge " + label_text
	interaction_radius = 95.0
	add_to_group("world_action_targets")
	EventBus.battle_finished.connect(_on_battle_finished)
	EventBus.quest_updated.connect(_on_quest_updated)
	_refresh.call_deferred()

static func local_story_available() -> bool:
	return permits_local_story(AuthGateway.is_authenticated(), preload("res://scripts/online/connection_profile.gd").is_public_alpha(), preload("res://scripts/online/story_opening_world_sync.gd").pilot_enabled(), not MultiplayerGateway.standalone_expedition_id.is_empty())

static func permits_local_story(authenticated: bool, public_alpha: bool, pilot: bool, expedition: bool) -> bool:
	return not pilot and not expedition and (not authenticated or public_alpha)

func _on_quest_updated(_id: String) -> void:
	_refresh()

func _online_sync() -> Node:
	var zone := get_tree().current_scene
	if zone == null:
		return null
	return zone.get_node_or_null("StoryVillageProgressionSync")

func _refresh() -> void:
	var online := _online_sync()
	if online != null:
		defeated = online.won(group_id)
		if defeated and not online.recruit_dialogue_seen(group_id) and (group_id != "village_nyx_encounter" or online.recruit_dialogue_seen("village_crimson_encounter")):
			_play_recruitment.call_deferred()
		_battle_ready = online.ready_for_group(group_id, quest_id) and not _recruiting
		visible = not online.known_won(group_id) and not online.known_won("gerald_boss_encounter")
		enabled = visible and not _recruiting
		_update_prompt(online)
		if _battle_ready:
			add_to_group("world_minimap_monsters")
		else:
			remove_from_group("world_minimap_monsters")
		return
	var q := GameState.quest_domain
	if local_story_available() and not bool(q.flags.get("village_gerald_defeated", false)):
		for old in ["village_clear_approach", "village_clear_ruins"]:
			q.quests.erase(old)
		if q.quest_state(FIRST_RECRUIT) == "not_started":
			q.start_quest(FIRST_RECRUIT)
		elif q.quest_state(FIRST_RECRUIT) == "complete" and q.quest_state(SECOND_RECRUIT) == "not_started":
			q.start_quest(SECOND_RECRUIT)
		elif q.quest_state(SECOND_RECRUIT) == "complete" and q.quest_state(FINAL_QUEST) == "not_started":
			q.start_quest(FINAL_QUEST)
	defeated = bool(q.flags.get("village_encounter_won_" + group_id, false))
	if defeated and not bool(q.flags.get("village_recruited_" + recruit_id, false)):
		_play_recruitment.call_deferred()
	_battle_ready = local_story_available() and not _recruiting and not bool(q.flags.get("village_gerald_defeated", false)) and not defeated and q.quest_state(quest_id) == "active" and (requires_quest.is_empty() or q.quest_state(requires_quest) == "complete")
	visible = local_story_available() and not defeated and not bool(q.flags.get("village_gerald_defeated", false))
	enabled = visible and not _recruiting
	_update_prompt(null)
	if _battle_ready:
		add_to_group("world_minimap_monsters")
	else:
		remove_from_group("world_minimap_monsters")

func _update_prompt(online: Node) -> void:
	var feet := get_node_or_null("FootBody/CollisionShape2D") as CollisionShape2D
	if feet != null:
		feet.set_deferred("disabled", not visible)
	if _battle_ready:
		prompt = "Challenge " + label_text
	elif online != null and not online.has_fresh_status():
		prompt = "Speak to " + label_text
	else:
		prompt = "Speak to " + label_text

func can_interact() -> bool:
	return super.can_interact() and not engaged and (local_story_available() or _online_sync() != null)

func interact() -> void:
	if not can_interact():
		return
	var zone := get_tree().current_scene
	if zone == null or zone.name != &"StandaloneVillage":
		return
	var player := zone.get("checkpoint_player") as CharacterBody2D
	if not is_instance_valid(player) or not bool(player.get("input_enabled")) or player.global_position.distance_to(global_position) > interaction_radius:
		return
	if not _battle_ready:
		var online := _online_sync()
		if online != null and not online.has_fresh_status():
			EventBus.toast_requested.emit("Village progress is syncing. Reconnect if this persists.")
		elif group_id == "village_nyx_encounter":
			EventBus.toast_requested.emit("Nyx: Meet the Crimson Witch first.")
		else:
			EventBus.toast_requested.emit("This challenge is not ready yet.")
		return
	engaged = true
	EventBus.encounter_requested.emit(group_id, self)

func receive_world_hit(amount: float) -> void:
	if amount > 0 and _battle_ready:
		interact()

func _on_battle_finished(result: Dictionary) -> void:
	if not engaged or str(result.get("group_id", "")) != group_id:
		return
	engaged = false
	var q := GameState.quest_domain
	if _online_sync() != null or not local_story_available() or not bool(result.get("victory", false)) or bool(q.flags.get("village_encounter_won_" + group_id, false)):
		return
	q.flags["village_encounter_won_" + group_id] = true
	GameState.save_now()
	_refresh()
	_play_recruitment.call_deferred()

func _play_recruitment() -> void:
	if _recruiting or not is_inside_tree() or recruit_id.is_empty():
		return
	var q := GameState.quest_domain
	var online := _online_sync()
	if online != null and (not online.won(group_id) or online.recruit_dialogue_seen(group_id)):
		return
	if online == null and (not bool(q.flags.get("village_encounter_won_" + group_id, false)) or bool(q.flags.get("village_recruited_" + recruit_id, false))):
		return
	_recruiting = true
	var zone := get_tree().current_scene
	var dialogue := zone.get_node_or_null("UI/Dialogue") as DialogueBox
	var player := zone.get("checkpoint_player") as CharacterBody2D
	var combat := zone.get_node_or_null("UI/Combat")
	while is_instance_valid(combat) and combat.get_child_count() > 0:
		await get_tree().process_frame
		if not is_inside_tree() or not is_instance_valid(zone):
			return
	if dialogue == null or dialogue.visible or not is_instance_valid(player):
		_recruiting = false
		return
	player.input_enabled = false
	player.velocity = Vector2.ZERO
	TouchInput.release()
	var dialogue_id := "village_crimson_recruit" if recruit_id == "crimson_witch_legendary" else "village_nyx_recruit"
	dialogue.open(dialogue_id)
	if dialogue.visible:
		await dialogue.closed
	if not is_inside_tree() or not is_instance_valid(zone):
		return
	if online != null:
		if await online.mark_recruit_dialogue_seen(group_id):
			EventBus.toast_requested.emit(label_text + " joined Kael's team.")
		else:
			EventBus.toast_requested.emit("Recruitment not saved. Reconnect to retry.")
	else:
		_finish_local_recruitment()
	_recruiting = false
	if is_instance_valid(player):
		player.input_enabled = true
	_refresh()

func _finish_local_recruitment() -> void:
	var q := GameState.quest_domain
	if not recruit_id.is_empty():
		if not AuthGateway.is_authenticated() and not GameState.roster_domain.owns_character(recruit_id):
			GameState.roster_domain.add_character(recruit_id)
		q.flags["village_recruited_" + recruit_id] = true
		GameState.roster_domain.deploy_village_recruits()
		if AuthGateway.is_authenticated():
			EventBus.party_changed.emit()
		EventBus.toast_requested.emit(label_text + " joined Kael's team.")
	if q.quest_ready(quest_id):
		q.complete_quest(quest_id)
		var next := str({FIRST_RECRUIT:SECOND_RECRUIT,SECOND_RECRUIT:FINAL_QUEST}.get(quest_id,""))
		if not next.is_empty():
			q.start_quest(next)
	GameState.save_now()
	_refresh()
