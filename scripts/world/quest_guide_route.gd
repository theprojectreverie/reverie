extends RefCounted
## Bounded, incremental route search using the actual player's collision shape.
## No map changes, no automatic movement, no fabricated navigation geometry.
const STEP := 32.0
const LIMIT := 16000
const DIRS := [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1),Vector2i(1,1),Vector2i(-1,1),Vector2i(1,-1),Vector2i(-1,-1)]
var path := PackedVector2Array()
var goal := Vector2.INF
var radius := 0.0
var origin := Vector2.ZERO
var searching := false
var failed := false
var _heap: Array = []
var _cost: Dictionary = {}
var _parent: Dictionary = {}
var _closed: Dictionary = {}
var _retry := 0

func clear() -> void:
	path.clear()
	goal = Vector2.INF
	searching = false
	failed = false
	_heap.clear()
	_cost.clear()
	_parent.clear()
	_closed.clear()

func _clear_motion(player: CharacterBody2D, a: Vector2, b: Vector2) -> bool:
	if a.distance_squared_to(b) < 0.01:
		return true
	var xf := player.global_transform
	xf.origin = a
	return not player.test_move(xf, b-a, null, 0.08, false)

func _approach(p: Vector2) -> Vector2:
	var delta := goal-p
	return p + delta.normalized() * maxf(0.0,delta.length()-radius)

func _world(k: Vector2i) -> Vector2:
	return origin + Vector2(k)*STEP

func _push(k: Vector2i, priority: float) -> void:
	var i := _heap.size()
	_heap.append([priority,k])
	while i > 0:
		var parent := floori(float(i-1)/2.0)
		if float(_heap[parent][0]) <= priority:
			break
		_heap[i] = _heap[parent]
		i = parent
	_heap[i] = [priority,k]

func _pop() -> Vector2i:
	var first: Vector2i = _heap[0][1]
	var last: Array = _heap.pop_back()
	if not _heap.is_empty():
		var i := 0
		while i*2+1 < _heap.size():
			var j := i*2+1
			if j+1 < _heap.size() and float(_heap[j+1][0]) < float(_heap[j][0]):
				j += 1
			if float(last[0]) <= float(_heap[j][0]):
				break
			_heap[i] = _heap[j]
			i = j
		_heap[i] = last
	return first

func _start(at: Vector2, target: Vector2, reach: float) -> void:
	clear()
	origin = at
	goal = target
	radius = reach
	_cost[Vector2i.ZERO] = 0.0
	_push(Vector2i.ZERO,at.distance_to(target))
	searching = true

func _finish(k: Vector2i, end: Vector2) -> void:
	var points := PackedVector2Array([end])
	while k != Vector2i.ZERO:
		points.append(_world(k))
		k = _parent[k]
	points.reverse()
	path = points
	searching = false
	_heap.clear()
	_cost.clear()
	_parent.clear()
	_closed.clear()

func _search(player: CharacterBody2D) -> void:
	var deadline := Time.get_ticks_usec()+3500
	for i in range(100):
		if _heap.is_empty() or _closed.size() >= LIMIT:
			searching = false
			failed = true
			_retry = Time.get_ticks_msec()+1500
			return
		var key := _pop()
		if _closed.has(key):
			continue
		_closed[key] = true
		var pos := _world(key)
		var finish := _approach(pos)
		# Limit long sweeps to nearby nodes to keep the incremental budget predictable.
		if pos.distance_to(finish) <= 160.0 and _clear_motion(player,pos,finish):
			_finish(key,finish)
			return
		for dir in DIRS:
			var next: Vector2i = key+dir
			if _closed.has(next):
				continue
			var cost := float(_cost[key])+Vector2(dir).length()*STEP
			if cost >= float(_cost.get(next,INF)):
				continue
			var point := _world(next)
			if not _clear_motion(player,pos,point):
				continue
			_cost[next] = cost
			_parent[next] = key
			_push(next,cost+maxf(0.0,point.distance_to(goal)-radius)*1.15)
		if Time.get_ticks_usec() >= deadline:
			return

## Returns the next reachable waypoint, or an invalid result while searching.
func update(player: CharacterBody2D, target: Vector2, reach: float) -> Dictionary:
	var at := player.global_position
	if not target.is_finite():
		clear()
		return {}
	if not goal.is_finite() or target.distance_to(goal)>24.0 or not is_equal_approx(reach,radius):
		_start(at,target,reach)
	# A clear direct approach wins even if a previous search was in progress.
	goal = target
	radius = reach
	if _clear_motion(player,at,_approach(at)):
		clear()
		return {"valid":true,"position":target,"direct":true}
	if searching and at.distance_to(origin)>96.0:
		_start(at,target,reach)
	if failed and Time.get_ticks_msec()>=_retry:
		_start(at,target,reach)
	if searching:
		_search(player)
	if path.is_empty():
		return {"valid":false,"searching":searching}
	# Only skip waypoints if a full player-body sweep verifies the shortcut.
	var chosen := -1
	for i in range(mini(path.size(),12)-1,-1,-1):
		if at.distance_to(path[i])>12.0 and _clear_motion(player,at,path[i]):
			chosen = i
			break
	if chosen >= 0:
		for i in range(chosen):
			path.remove_at(0)
		return {"valid":true,"position":path[0],"direct":false}
	_start(at,target,reach)
	return {"valid":false,"searching":true}
