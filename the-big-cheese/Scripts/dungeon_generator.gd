extends Node2D

@export var room_scenes: Array[PackedScene] = []
@export var room_size: Vector2i = Vector2i(2880, 3040)
@export var dungeon_width: int = 6
@export var dungeon_height: int = 6
@export var max_rooms: int = 15
@export_range(0.0, 1.0, 0.05) var branch_chance: float = 0.7
@export var generation_attempts: int = 1000

#Signal added by Cassius, to make a map for the pathfinding.
signal RoomsGenerated

const DIRECTIONS = [
	Vector2i.UP,
	Vector2i.RIGHT,
	Vector2i.DOWN,
	Vector2i.LEFT
]

var room_types: Array[Dictionary] = []
var grid: Dictionary = {}


func _ready() -> void:
	randomize()
	load_room_types()
	generate_dungeon()


func load_room_types() -> void:
	room_types.clear()

	for scene in room_scenes:
		if scene == null:
			continue

		var room = scene.instantiate()

		if room is DungeonRoom:
			room_types.append({
				"scene": scene,
				"doors": room.get_doors()
			})

		room.free()


func generate_dungeon() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	grid.clear()

	if room_types.is_empty():
		push_error("No valid room scenes assigned.")
		return

	if dungeon_width < 1 or dungeon_height < 1:
		return

	var target = mini(max_rooms, dungeon_width * dungeon_height)

	if target < 1:
		return

	var start = Vector2i.ZERO
	var visited: Dictionary = {start: true}
	var active: Array[Vector2i] = [start]

	grid[start] = [false, false, false, false]

	while not active.is_empty() and visited.size() < target:
		var current_index = active.size() - 1

		if randf() < branch_chance:
			current_index = randi_range(0, active.size() - 1)

		var current = active[current_index]
		var choices: Array[Vector2i] = []

		for direction in DIRECTIONS:
			var next_pos = current + direction

			if not is_inside_grid(next_pos):
				continue

			if visited.has(next_pos):
				continue

			choices.append(next_pos)

		if choices.is_empty():
			active.remove_at(current_index)
			continue

		var next_pos: Vector2i = choices.pick_random()
		var direction_index = direction_between(current, next_pos)
		var opposite_index = (direction_index + 2) % 4

		grid[current][direction_index] = true
		grid[next_pos] = [false, false, false, false]
		grid[next_pos][opposite_index] = true

		visited[next_pos] = true
		active.append(next_pos)
	
	#for attempt in range(generation_attempts):
		#var path: Array[Vector2i] = [Vector2i.ZERO]
		#var visited: Dictionary = {Vector2i.ZERO: true}
#
		#while path.size() < target:
			#var current = path.back()
			#var choices: Array[Vector2i] = []
#
			#for direction in DIRECTIONS:
				#var next_pos = current + direction
#
				#if not is_inside_grid(next_pos):
					#continue
#
				#if visited.has(next_pos):
					#continue
#
				#choices.append(next_pos)
#
			#if choices.is_empty():
				#break
#
			#var next_pos: Vector2i = choices.pick_random()
			#path.append(next_pos)
			#visited[next_pos] = true
#
		#if path.size() > best_path.size():
			#best_path = path.duplicate()
#
		#if best_path.size() == target:
			#break
#
	#for i in range(best_path.size()):
		#var pos = best_path[i]
		#var doors: Array[bool] = [false, false, false, false]
#
		#if i > 0:
			#var previous = best_path[i - 1]
			#doors[direction_between(pos, previous)] = true
#
		#if i < best_path.size() - 1:
			#var next_pos = best_path[i + 1]
			#doors[direction_between(pos, next_pos)] = true
#
		#grid[pos] = doors
#
	for pos in grid:
		place_room(pos)
		
	RoomsGenerated.emit()


func direction_between(from: Vector2i, to: Vector2i) -> int:
	var difference = to - from

	for i in range(4):
		if DIRECTIONS[i] == difference:
			return i

	return -1


func doors_match(a: Array, b: Array) -> bool:
	for i in range(4):
		if a[i] != b[i]:
			return false

	return true


func place_room(pos: Vector2i) -> void:
	var required_doors: Array = grid[pos]
	var compatible: Array[Dictionary] = []

	for room_type in room_types:
		if doors_match(room_type["doors"], required_doors):
			compatible.append(room_type)

	if compatible.is_empty():
		push_warning("No matching room for doors: " + str(required_doors))
		return

	var chosen = compatible.pick_random()
	var room = chosen["scene"].instantiate()

	add_child(room)

	room.position = Vector2(
		pos.x * room_size.x,
		pos.y * room_size.y
	)
	

func is_inside_grid(pos: Vector2i) -> bool:
	return (
		pos.x >= 0
		and pos.y >= 0
		and pos.x < dungeon_width
		and pos.y < dungeon_height
	)

func GetPathableTiles() -> Dictionary:
	var TileSize = 16
	
	#If walkable, val is true, if not, val is false
	var TileMapArray: Dictionary = {}
	
	for room in get_children():
		#if !room.is_queued_for_deletion():
			var Layers := room.find_children("*", "TileMapLayer", true, false)
			for i: TileMapLayer in Layers:
				var UsedRect: Rect2i = i.get_used_rect()
				
				for x in range(UsedRect.position.x, UsedRect.end.x):
					for y in range(UsedRect.position.y, UsedRect.end.y):
						var Cell := Vector2i(x, y)
						if i.get_cell_tile_data(Cell) && i.name == "Floor":
							TileMapArray[y][x] = true
						elif i.get_cell_tile_data(Cell) && i.name == "Walls":
							TileMapArray[y][x] = false
	return TileMapArray
