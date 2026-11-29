extends Interactable
@export var display_name: String = ""
@export var dialogue_id: String = ""
@export var resident: bool = true
@export var patrol_distance := 22.0
var home: Vector2
var direction := 1.0
var pause := 1.5
var original_scale := Vector2.ONE
@onready var art = get_node_or_null("Visual/Art") as AnimatedSprite2D
@onready var feet = get_node_or_null("FootBody") as PhysicsBody2D
@onready var animator = get_node_or_null("AnimationPlayer") as AnimationPlayer
func _ready() -> void:
 super._ready()
 prompt = ("Talk to " if resident else "Examine ") + display_name
 interaction_radius = 78.0
 home = position
 if art: original_scale = art.scale
 if resident: add_to_group("world_minimap_npcs")
func _physics_process(delta: float) -> void:
 if not resident or not is_instance_valid(feet) or not is_instance_valid(art): return
 var p = get_tree().get_first_node_in_group("player")
 if not is_instance_valid(p) or not p.input_enabled or p.global_position.distance_to(global_position)<115.0:
  if animator and animator.current_animation != "idle": animator.play("idle")
  if art.animation != &"idle": art.play("idle")
  return
 if pause>0.0:
  pause-=delta
  if animator and animator.current_animation != "idle": animator.play("idle")
  if art.animation != &"idle": art.play("idle")
  return
 var target := home+Vector2(direction*patrol_distance,0)
 var motion := position.direction_to(target)*minf(16.0*delta,position.distance_to(target))
 if motion.length()<0.01 or feet.test_move(feet.global_transform,motion):
  direction*=-1.0
  pause=1.5
  return
 position+=motion
 art.flip_h=motion.x>0.0
 if animator and animator.is_playing():
  animator.stop()
  $Visual.scale = Vector2.ONE
 if art.animation != &"walk": art.play("walk")
func interact() -> void:
 if not can_interact(): return
 var q=get_parent().get_parent().get_node_or_null("DollhouseTrial")
 if q and dialogue_id=="act2_dollhouse_maid":
  q.speak_to_maid()
  EventBus.dialogue_requested.emit("act2_dollhouse_maid_trial_done" if q.completed else "act2_dollhouse_maid_trial_start")
  return
 EventBus.dialogue_requested.emit(dialogue_id)

