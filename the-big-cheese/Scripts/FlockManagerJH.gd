extends Node
class_name FlockManagerJH

enum ClusterState { CHASE, AMBUSH, FLANK, FLEE, SCATTER }


class Cluster:
	var members: Array = []
	var centroid: Vector2 = Vector2.ZERO
	var state: int = 0
	var target: Vector2 = Vector2.ZERO

#Algorithm constants 
const MIN_BOIDS_PER_CLUSTER: int = 2
const RECLUSTER_INTERVAL: float = 0.35
const MAX_ITERATIONS: int = 4
const CONVERGENCE_SQ: float = 4.0

# Inspector references and tuning
@export var player: Node2D
@export var pathfinder: Node = get_node_or_null("../Pathfinding") #Cassius' A* manager
@export var clusterCount: int = 3
@export var offsetDistance: float = 200.0
@export var scatterPoints: Array[Vector2] = []

# Runtime state
var _boids: Array[RatFlockingJH] = []
var _clusters: Array[Cluster] = []
var _boidCluster: Dictionary = {} #RatFlockingJH -> Cluster
var _reclusterTimer: float = 0.0
var _stateOverride: int = -1


func _ready() -> void:
	for node in get_tree().get_nodes_in_group("Boids"):
		if node is RatFlockingJH:
			register_boid(node)


func register_boid(boid: RatFlockingJH) -> void:
	if boid not in _boids:
		_boids.append(boid)
		boid.set_mediator(self)


func unregister_boid(boid: RatFlockingJH) -> void:
	_boids.erase(boid)
	var cluster: Cluster = _boidCluster.get(boid)
	if cluster:
		cluster.members.erase(boid)
	_boidCluster.erase(boid)


func _physics_process(delta: float) -> void:
	if _boids.is_empty():
		return

	_reclusterTimer -= delta
	if _reclusterTimer <= 0.0:
		_reclusterTimer = RECLUSTER_INTERVAL
		_run_kmeans()
		_update_cluster_states()

	_update_cluster_targets()


func set_all_clusters_state(newState: ClusterState) -> void:
	_stateOverride = newState
	for c in _clusters:
		c.state = newState


func clear_global_state_override() -> void:
	_stateOverride = -1
	_update_cluster_states()


func get_cluster_mates(boid: RatFlockingJH) -> Array:
	var cluster: Cluster = _boidCluster.get(boid)
	return cluster.members if cluster else _boids


func get_other_centroids(boid: RatFlockingJH) -> Array[Vector2]:
	var myCluster: Cluster = _boidCluster.get(boid)
	var others: Array[Vector2] = []
	for c in _clusters:
		if c != myCluster:
			others.append(c.centroid)
	return others


func get_cluster_next_corner(boid: RatFlockingJH) -> Vector2:
	var cluster: Cluster = _boidCluster.get(boid)
	if cluster:
		return cluster.target
	return player.global_position if is_instance_valid(player) else boid.global_position


	#debugging to see what state each rat has been assigned (this is then used in RatFlocking and updates a label) 
func get_boid_current_state(boid: RatFlockingJH) -> String:
	var cluster: Cluster = _boidCluster.get(boid)
	if cluster:
		return ClusterState.keys()[cluster.state]
	return "UNASSIGNED"
	
func get_boid_cluster_index(boid: RatFlockingJH) -> int:
	var cluster: Cluster = _boidCluster.get(boid)
	return _clusters.find(cluster) 
		
		
		

func _run_kmeans() -> void:
	var maxK: int = maxi(1, _boids.size() / MIN_BOIDS_PER_CLUSTER)
	var k: int = mini(clusterCount, maxK)
	if k <= 0:
		return

	#Rebuild cluster objects only if k changed
	if _clusters.size() != k:
		_clusters.clear()
		var step: float = float(_boids.size()) / k
		for i in range(k):
			var c := Cluster.new()
			c.centroid = _boids[int(i * step)].global_position
			_clusters.append(c)

	for _iter in range(MAX_ITERATIONS):
		for c in _clusters:
			c.members.clear()

		#Assign each boid to its nearest centroid
		for boid in _boids:
			var bestIdx: int = 0
			var minDistSq: float = boid.global_position.distance_squared_to(_clusters[0].centroid)
			for j in range(1, k):
				var dSq: float = boid.global_position.distance_squared_to(_clusters[j].centroid)
				if dSq < minDistSq:
					minDistSq = dSq
					bestIdx = j
			_clusters[bestIdx].members.append(boid)

		#Recalculate centroids and check for convergence
		var converged: bool = true
		for c in _clusters:
			if c.members.is_empty():
				continue
			var sum := Vector2.ZERO
			for b in c.members:
				sum += b.global_position
			var mean: Vector2 = sum / c.members.size()

			if mean.distance_squared_to(c.centroid) > CONVERGENCE_SQ:
				converged = false
			c.centroid = mean

		if converged:
			break

	#Refresh lookup dictionary boid -> Cluster
	_boidCluster.clear()
	for c in _clusters:
		for boid in c.members:
			_boidCluster[boid] = c



func _update_cluster_states() -> void:
	for i in range(_clusters.size()):
		if _stateOverride != -1:
			_clusters[i].state = _stateOverride
		elif i == 0:
			_clusters[i].state = ClusterState.CHASE
		elif i == 1:
			_clusters[i].state = ClusterState.AMBUSH
		else:
			_clusters[i].state = ClusterState.FLANK


func _update_cluster_targets() -> void:
	var k: int = _clusters.size()
	for i in range(k):
		var rawTarget: Vector2 = _get_raw_target(_clusters[i], i, k)
		_clusters[i].target = _query_pathfinder(_clusters[i].centroid, rawTarget)

#if I or someone else wanted to make more states you would initalize the logic here
func _get_raw_target(cluster: Cluster, idx: int, totalK: int) -> Vector2:
	if not is_instance_valid(player):
		return cluster.centroid

	var playerPos: Vector2 = player.global_position
	var playerVel: Vector2 = player.velocity if "velocity" in player else Vector2.ZERO
	var heading: float = playerVel.angle() if playerVel.length_squared() > 10.0 else 0.0

	match cluster.state:
		ClusterState.CHASE:
			return playerPos
			
		ClusterState.AMBUSH:
			if playerVel.length_squared() > 10.0:
				return playerPos + playerVel.normalized() * offsetDistance
			return playerPos
			
		ClusterState.FLANK:
			var angle: float = (TAU / maxi(1, totalK)) * idx
			return playerPos + Vector2.from_angle(heading + angle) * offsetDistance
			
		ClusterState.FLEE:
			var away: Vector2 = (cluster.centroid - playerPos).normalized()
			return cluster.centroid + away * (offsetDistance * 2.0)
			
		ClusterState.SCATTER:
			if not scatterPoints.is_empty():
				return scatterPoints[idx % scatterPoints.size()]
			return playerPos

	return playerPos


func _query_pathfinder(fromPos: Vector2, targetPos: Vector2) -> Vector2:
	if is_instance_valid(pathfinder) and pathfinder.has_method("Pathfind"):
		#Pathfinder returns an Array, containing each tile from start to end, along the shortest path.
		#You will need to change _update_cluster_targets to match the output from the pathfind func.
		return pathfinder.Pathfind(targetPos, fromPos)
	return targetPos
