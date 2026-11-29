extends Interactable
## Peaceful authored regional resident; does not create a quest or encounter.
@export var display_name := "Resident"
@export var dialogue_id := ""

func _ready() -> void:
	super._ready()
	prompt = "Talk to " + display_name
	interaction_radius = 66.0
	add_to_group("world_minimap_npcs")

func interact() -> void:
	if not can_interact():
		return
	var zone := get_tree().current_scene
	if zone == null or not zone.is_ancestor_of(self):
		return
	var player := zone.get("checkpoint_player") as CharacterBody2D
	var binding := zone.get_node_or_null("ZoneUIBinding")
	var dialogue := zone.get_node_or_null("UI/Dialogue") as DialogueBox
	if not is_instance_valid(player) or not player.input_enabled or player.network_recovery_paused:
		return
	if player.global_position.distance_to(global_position) > interaction_radius or binding == null or dialogue == null:
		return
	if binding._travel_or_combat_busy() or binding._dialogue_busy() or binding.router.active_overlay != null:
		return
	dialogue.open(dialogue_id)
	if dialogue.visible:
		binding._suspend()
		dialogue.closed.connect(_on_closed.bind(binding), CONNECT_ONE_SHOT)

func _on_closed(_id: String, binding: Node) -> void:
	if is_instance_valid(binding):
		binding._resume()
