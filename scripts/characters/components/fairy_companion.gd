extends Node2D
## Behaviour only: all art and animation frames are authored in the companion scene.
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var player: Player = get_parent() as Player
const DIRECTIONS = [&"south", &"south", &"east", &"east", &"north", &"north", &"west", &"west"]
var _hover_time := 0.0
var _follow_position := Vector2.ZERO
var _initialized := false
func _process(delta: float) -> void:
    if player == null or player.visual == null or player.visual.animator == null:
        return
    visible = player.avatar_id == "kael"
    if not visible:
        return
    var facing: int = clampi(player.visual.animator.direction, 0, 7)
    var next: StringName = DIRECTIONS[facing]
    if sprite.animation != next:
        sprite.play(next)
    _hover_time += delta
    var anchor := player.to_global(Vector2(51, -85))
    if not _initialized or _follow_position.distance_to(anchor) > 180.0:
        _follow_position = anchor
        _initialized = true
    else:
        _follow_position = _follow_position.lerp(anchor, 1.0 - exp(-delta * 9.0))
    global_position = _follow_position + Vector2(0, sin(_hover_time * 2.8) * 3.0)