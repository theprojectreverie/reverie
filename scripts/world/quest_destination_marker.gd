class_name QuestDestinationMarker
extends Node2D
## World-space quest beacon. Its visual hierarchy is authored in the scene;
## this script only resolves the live target and animates existing nodes.

var _time := 0.0
var _distance := INF

@export var tutorial_mode := ""
@onready var _arrow: Sprite2D = $GuideArrow
var _height := 82.0
var _route := preload("res://scripts/world/quest_guide_route.gd").new()
var _route_position := Vector2.ZERO
var _route_active := false

func _route_to(player: Node2D, target: Vector2, reach: float) -> void:
	_route_active = false
	if not player is CharacterBody2D:
		return
	var result: Dictionary = _route.update(player, target, reach)
	if not result.get("valid",false):
		visible = false
		return
	if not result.get("direct",false):
		_route_active = true
		_route_position = result.position


func _ready() -> void:
	z_index = 35
	set_process(true)

func _tutorial_target(chapter: Node2D) -> Node2D:
	if tutorial_mode == "bedroom":
		return chapter.get_node_or_null("ExitTrigger").get_child(0) as Node2D
	if tutorial_mode == "training":
		if chapter.get("sparring") or chapter.get("finishing") or not str(chapter.get("dialogue_stage")).is_empty():
			return null
		return chapter.get_node_or_null("TutorialProps/PracticeDummy") if chapter.get("practice_ready") and not chapter.get("dummy_complete") else chapter.get_node_or_null("CompanionNPC")
	return null

func _process(delta: float) -> void:
	_time += delta
	var chapter := get_parent() as Node2D
	if not tutorial_mode.is_empty():
		var player := chapter.get_node_or_null("Kael") as Node2D
		var target := _tutorial_target(chapter)
		visible = is_instance_valid(target) and is_instance_valid(player) and bool(player.get("input_enabled")) and not bool(player.get("network_recovery_paused"))
		if visible:
			global_position = target.global_position
			_height = 72.0 if tutorial_mode == "bedroom" else 108.0
			_distance = player.global_position.distance_to(global_position)
			_route_to(player, global_position, 0.0 if tutorial_mode == "bedroom" else 42.0)
			_animate_nodes()
		return
	if chapter != null and (str(chapter.name).begins_with("StandaloneZone") or chapter.name=="StandaloneVillage"):
		var guidance: Dictionary = chapter.get_meta("chapter_navigation",{})
		var player := chapter.get("checkpoint_player") as Node2D
		visible = bool(guidance.get("valid",false)) and is_instance_valid(player) and not bool(player.get("network_recovery_paused")) and bool(player.get("input_enabled"))
		if visible:
			global_position = guidance.position
			_height = float(guidance.get("arrow_height", 100.0))
			_distance = player.global_position.distance_to(global_position)
			_route_to(player, global_position, float(guidance.get("approach_radius", 0.0 if guidance.get("portal",false) else 42.0)))
			_animate_nodes()
		return
	var quest_id: String = GameState.quest_domain.tracked_quest()
	if quest_id.is_empty():
		visible = false
		return
	var definition := ContentDB.get_quest(quest_id)
	if definition.is_empty() or GameState.quest_domain.quest_state(quest_id) == "complete":
		visible = false
		return
	var world := get_parent().get_parent()
	if world is GreenwardWorld:
		if str(definition.get("region", "greenward")) != (world as GreenwardWorld).region_id:
			visible = false
			return
	var target_position: Vector2 = GameState.quest_domain.quest_target_position(quest_id)
	var game_screen := get_tree().get_first_node_in_group("game_screen")
	if game_screen != null and game_screen.get("quest_resolver") is QuestNavigationResolver:
		var resolver := game_screen.get("quest_resolver") as QuestNavigationResolver
		var player_node := get_tree().get_first_node_in_group("player")
		var resolver_player_position: Vector2 = player_node.global_position if player_node is Node2D else GameState.quest_domain._find_player_position()
		var resolved := resolver.get_resolved_target((world as GreenwardWorld).region_id if world is GreenwardWorld else GameState.session_domain.player_region, resolver_player_position)
		if not bool(resolved.get("valid", false)) or not bool(resolved.get("same_frame", false)):
			visible = false
			return
		var resolved_position: Variant = resolved.get("target_local_pos", null)
		if typeof(resolved_position) == TYPE_VECTOR2:
			target_position = resolved_position as Vector2
	global_position = target_position
	var marker_player := get_tree().get_first_node_in_group("player")
	var marker_player_position: Vector2 = marker_player.global_position if marker_player is Node2D else GameState.quest_domain._find_player_position()
	_distance = marker_player_position.distance_to(global_position)
	visible = true
	_route_to(marker_player,global_position,42.0)
	_animate_nodes()


func _animate_nodes() -> void:
	if _arrow == null:
		return
	# The arrow is an authored texture. Move and rotate it, never generate artwork.
	var bob := sin(_time * 3.1) * 5.0
	var local_anchor := to_local(_route_position) + Vector2(0,-48+bob) if _route_active else Vector2(0, -_height + bob)
	var canvas := get_global_transform_with_canvas()
	var projected := canvas * local_anchor
	var viewport := get_viewport_rect().size
	var zoom := maxf(0.01,canvas.get_scale().abs().y)
	var portrait := viewport.x / maxf(1.0,viewport.y) < 0.85
	_arrow.scale = Vector2.ONE * (1.65 if portrait else 1.10) / zoom
	# Avoid the chapter HUD's party panel, minimap, right-side buttons and touch controls.
	# The opening scenes use their own simpler HUD and need only a narrow inset.
	var chapter := get_parent()
	var full_hud := chapter != null and (str(chapter.name).begins_with("StandaloneZone") or chapter.name == "StandaloneVillage")
	var low := Vector2(64,100)
	var high := Vector2(64,110)
	if full_hud:
		low = Vector2(90,300) if portrait else Vector2(230,100)
		high = Vector2(240,380) if portrait else Vector2(260,110)
	elif portrait:
		low = Vector2(90,180)
		high = Vector2(90,260)
	var safe := Rect2(low,(viewport-low-high).max(Vector2.ONE))
	if safe.has_point(projected):
		_arrow.position = local_anchor
		_arrow.rotation = 0.0
	else:
		var edge := projected.clamp(safe.position, safe.end)
		_arrow.position = canvas.affine_inverse() * edge
		var direction := canvas.affine_inverse().basis_xform(projected - edge)
		_arrow.rotation = direction.angle() - PI / 2.0
	_arrow.modulate.a = 0.9 + 0.1 * sin(_time * 3.1)
