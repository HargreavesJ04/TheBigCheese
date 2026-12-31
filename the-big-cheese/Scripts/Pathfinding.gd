#https://medium.com/@nicholas.w.swift/easy-a-star-pathfinding-7e6689c7f7b2

class_name Pathfinding
extends Node

@onready var DungeonGenerator: Node2D = get_node_or_null("../DungeonGenerator")
var TilemapArray: Dictionary

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	DungeonGenerator.RoomsGenerated.connect(_GetTilemap)
	if DungeonGenerator.AreRoomsGenerated:
		_GetTilemap()

func Pathfind(GoalTile, StartTile) -> Array:
	
	var Distance: Dictionary = {}
	var Previous: Dictionary = {}
	
	for N in TilemapArray.keys():
		Distance[N] = INF
		Previous[N] = null
		
	Distance[StartTile] = 0.0
	var Unvisited: Array = [[0.0, StartTile]]
	while not Unvisited.is_empty():
		var LowestCostIndex = 0
		for i in range(1, Unvisited.size()):
			if Unvisited[i][0] < Unvisited[LowestCostIndex][0]:
				LowestCostIndex = i
		
		var Current: Array = Unvisited.pop_at(LowestCostIndex)
		var CurrentNodeDist: float = Current[0]
		var NodeID: Variant = Current[1]
		
		if NodeID == GoalTile:
			break
		
		if CurrentNodeDist > Distance[NodeID]:
			continue
		
		for edge in TilemapArray.get(NodeID, []):
			var Neighbour: Variant = edge[0]
			var Weight: float = edge[1]
			var NewDistance: float = CurrentNodeDist + Weight
		
			if NewDistance < Distance.get(Neighbour, INF):
				Distance[Neighbour] = NewDistance
				Previous[Neighbour] = NodeID
				Unvisited.append([NewDistance, Neighbour])
	
	var ShortestPath: Array = []
	var CurrentStep: Variant = GoalTile
	
	if Distance.get(GoalTile, INF) == INF:
		return ShortestPath
		
	while CurrentStep != null:
		ShortestPath.append(CurrentStep)
		CurrentStep = Previous.get(CurrentStep, null)
	ShortestPath.reverse()
	
	return ShortestPath

func _GetTilemap() -> void:
	TilemapArray = DungeonGenerator.GetPathableTiles()
