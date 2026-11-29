extends Interactable
@export var display_name: String = ""
@export var dialogue_id: String = ""
@export var resident: bool = true
@export var patrol_offsets: PackedVector2Array = PackedVector2Array()
@onready var feet: StaticBody2D = $FootBody
@onready var art: Sprite2D = $Visual/Art
var home: Vector2
var index := 0
var rest := 1.0
var clock := 0.0
var art_home: Vector2
func _ready() -> void:
 super._ready()
 prompt = "Talk to " + display_name
 interaction_radius = 78.0
 home = position
 art_home = art.position
 feet.collision_mask = 7
 add_to_group("world_minimap_npcs")
func _physics_process(delta: float) -> void:
 var p = get_tree().get_first_node_in_group("player")
 if patrol_offsets.is_empty() or not is_instance_valid(p) or not p.input_enabled or p.global_position.distance_to(global_position) < 105.0:
  art.position = art_home
  return
 if rest > 0:
  rest -= delta
  art.position = art_home
  return
 var goal := home + patrol_offsets[index]
 var motion := position.direction_to(goal)*minf(30.0*delta,position.distance_to(goal))
 if motion.length() < 0.05 or feet.test_move(feet.global_transform,motion):
  index = (index+1)%patrol_offsets.size()
  rest = 0.8
  return
 position += motion
 if absf(motion.x)>0.05: art.flip_h = motion.x>0
 clock += delta
 art.position = art_home + Vector2(0,-absf(sin(clock*10.0))*1.8)
func interact() -> void:
 if can_interact(): EventBus.dialogue_requested.emit(dialogue_id)
