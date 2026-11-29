extends Interactable
## Peaceful authored regional resident; does not create a quest or encounter.
@export var display_name := "Resident"
@export var dialogue_id := ""
@export var patrol_distance := 24.0
@export var patrol_speed := 16.0
var _home: Vector2
var _direction := 1.0
var _pause := 1.5
var _art: AnimatedSprite2D
var _feet: AnimatableBody2D
var _breath: AnimationPlayer
var _zone: Node2D
var _walk_started := false

func _ready() -> void:
	super._ready()
	prompt = "Talk to " + display_name
	interaction_radius = 66.0
	add_to_group("world_minimap_npcs")
	_home = global_position
	_art = get_node_or_null("Art") as AnimatedSprite2D
	if _art == null:
		_art = get_node_or_null("VisualPivot/Art") as AnimatedSprite2D
	_feet = get_node_or_null("FootBody") as AnimatableBody2D
	_breath = get_node_or_null("AnimationPlayer") as AnimationPlayer
	_pause += fposmod(float(abs(dialogue_id.hash())), 2.0)
	_zone = get_parent().get_parent() as Node2D

func _idle() -> void:
	if _art != null and _art.animation != &"idle":
		_art.flip_h = false
		_art.play("idle")
	if _breath != null and not _breath.is_playing():
		_breath.play("breathe")

func _physics_process(delta: float) -> void:
	if _art == null or _feet == null or not is_instance_valid(_zone) or not _art.sprite_frames.has_animation("walk"):
		return
	var player := _zone.get("checkpoint_player") as CharacterBody2D
	if not is_instance_valid(player) or not player.input_enabled or player.network_recovery_paused or player.global_position.distance_to(global_position) < 105.0:
		_idle()
		return
	if _pause > 0.0:
		_pause -= delta
		_idle()
		return
	var target := _home + Vector2(patrol_distance * _direction, 0)
	var motion := global_position.direction_to(target) * minf(patrol_speed * delta, global_position.distance_to(target))
	if motion.length_squared() < 0.01:
		_direction *= -1.0
		_pause = 1.6
		_idle()
		return
	var next := global_position + motion
	var cp = preload("res://scripts/world/six_zone_reverie/six_zone_checkpoint.gd")
	var locomotion = player.get_node("LocomotionComponent")
	if not cp.safe_position(_zone, _zone.to_local(next)) or locomotion._water_depth_at(next) > 0.0 or _feet.test_move(_feet.global_transform, motion, null, 0.08, true):
		_direction *= -1.0
		_pause = 2.0
		_idle()
		return
	global_position = next
	_art.flip_h = motion.x < 0.0
	if _breath != null and _breath.is_playing():
		_breath.stop()
		$VisualPivot.scale = Vector2.ONE
	if _art.animation != &"walk":
		_art.play("walk")
	_walk_started = true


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
