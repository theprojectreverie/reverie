extends SceneTree
const MAP = "res://scenes/world/act2/zone_02_circus_draft.tscn"
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var world := (load(MAP) as PackedScene).instantiate() as Node2D
	root.add_child(world)
	var player := world.get_node("Player") as CharacterBody2D
	var floor_layer := world.get_node("Paving") as TileMapLayer
	var camera := Camera2D.new()
	world.add_child(camera)
	camera.enabled = true
	camera.make_current()
	player.get_node("Camera2D").set("enabled",false)
	root.size = Vector2i(1280,800)
	var samples := {"overview":Vector3(32,1600,0.18),"entrance":Vector3(32,2510,0.8),"carousel":Vector3(-960,1410,0.75),"wheel":Vector3(-640,850,0.72),"big_top":Vector3(1024,1110,0.7),"east":Vector3(768,1860,0.75),"coaster":Vector3(128,650,0.65)}
	for i in range(5):
		await physics_frame
	var headless := DisplayServer.get_name() == "headless"
	if not headless:
		for key in samples:
			var v: Vector3 = samples[key]
			camera.global_position = Vector2(v.x,v.y)
			camera.zoom = Vector2(v.z,v.z)
			camera.force_update_scroll()
			await process_frame
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			print("CAPTURE ",key," ",img.save_png("res://artifacts/qa/circus_"+key+".png"))
	var state := world.get_world_2d().direct_space_state
	var shape := CircleShape2D.new()
	shape.radius = 13
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.collision_mask = 1
	var open := {}
	var cells := floor_layer.get_used_cells()
	for cell in cells:
		query.transform = Transform2D(0,floor_layer.to_global(floor_layer.map_to_local(cell)))
		if state.intersect_shape(query,1).is_empty(): open[cell] = true
	var start := floor_layer.local_to_map(floor_layer.to_local(player.global_position))
	var seen := {}
	var queue: Array[Vector2i] = []
	if open.has(start):
		seen[start]=true
		queue.append(start)
	var cursor := 0
	while cursor < queue.size():
		var cell := queue[cursor]
		cursor+=1
		for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var n: Vector2i = cell+d
			if open.has(n) and not seen.has(n):
				query.transform = Transform2D(0,floor_layer.to_global(floor_layer.map_to_local(cell))+ (floor_layer.map_to_local(n)-floor_layer.map_to_local(cell))*0.5)
				if not state.intersect_shape(query,1).is_empty(): continue
				seen[n]=true
				queue.append(n)
	print("NAV cells=",cells.size()," open=",open.size()," reachable=",seen.size()," spawn=",start)
	for marker in world.get_node("AttractionPlacement").get_children():
		var c := floor_layer.local_to_map(floor_layer.to_local(marker.global_position))
		var near := 0
		for x in range(-5,6):
			for y in range(-5,6):
				if seen.has(c+Vector2i(x,y)): near+=1
		print("LANDMARK ",marker.name," nearby accessible cells=",near)
	var bad := 0
	for group in ["Architecture","Props"]:
		var branch := world.get_node(group) as Node2D
		if not branch.y_sort_enabled:bad+=1
		for prop in branch.get_children():
			for child in prop.get_children():
				if child is Sprite2D and child.z_index != 0:
					print("DEPTH override ",prop.name,"/",child.name,": ",child.z_index)
					bad+=1
	print("DEPTH root=",world.y_sort_enabled," exceptions=",bad)
	for node in world.find_children("*","AnimationPlayer",true,false):
		if node.name=="AmbientAnimation" and not node.is_playing():print("ANIM NOT PLAYING ",node.get_path())
	print("QA COMPLETE")
	quit()

