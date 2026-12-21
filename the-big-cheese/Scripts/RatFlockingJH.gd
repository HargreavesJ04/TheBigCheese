extends CharacterBody2D
class_name RatFlockingJH

# Movement Parameters
@export var speed: float = 1500.0
@export var maxForce: float = 2000.0 # cap how sharply the boids can turn
@export var perceptionRadius: float = 450.0 # vision in pixels to search for other boids
@export var separationRadius: float = 300.0 # needs to be tuned relative to the current maze corridor width

# Steering Weights
@export var alignmentWeight: float = 1.5 # weight to steer toward the average heading of the flock
@export var cohesionWeight: float = 1.0 # weight to steer to the average center position of the flock
@export var separationWeight: float = 3.5 # weight to steer away from other boids
@export var targetWeight: float = 7.0 # weight for seeking the target (player)
@export var clusterRepulsionWeight: float = 1.0 # pushes different packs apart

@onready var stateLabel: Label = get_node_or_null("StateLabel")
var _mediator: FlockManagerJH = null


func set_mediator(mediator: FlockManagerJH) -> void:
	_mediator = mediator


func _ready() -> void:
	if velocity == Vector2.ZERO:
		velocity = Vector2.from_angle(randf() * TAU) * speed


func _exit_tree() -> void:
	if is_instance_valid(_mediator):
		_mediator.unregister_boid(self)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_mediator):
		return

	velocity += _calculate_steering() * delta
	_enforce_cruise_speed()
	_move_and_bounce()

	if velocity.length_squared() > 0.0:
		rotation = velocity.angle()
	#better for demonstration this changes the label text to the rats current state 
	if stateLabel: 
		var stateName: String = _mediator.get_boid_current_state(self)
		var clusterID: int = _mediator.get_boid_cluster_index(self)
		stateLabel.text = "%d: %s" % [clusterID, stateName]
		stateLabel.rotation = -rotation
		
# Movement

func _calculate_steering() -> Vector2:
	var mates: Array = _mediator.get_cluster_mates(self)
	var otherCentroids: Array[Vector2] = _mediator.get_other_centroids(self)
	var nextCorner: Vector2 = _mediator.get_cluster_next_corner(self)

	var totalSteering := Vector2.ZERO
	totalSteering += alignment(mates) * alignmentWeight
	totalSteering += cohesion(mates) * cohesionWeight
	totalSteering += separation(mates) * separationWeight
	totalSteering += repel_other_clusters(otherCentroids) * clusterRepulsionWeight
	totalSteering += seek(nextCorner) * targetWeight

	return totalSteering.limit_length(maxForce)


func _enforce_cruise_speed() -> void:
	var minSpeed: float = speed * 0.75
	if velocity.length_squared() < 1.0:
		velocity = Vector2.RIGHT.rotated(rotation) * minSpeed
	else:
		velocity = velocity.normalized() * clampf(velocity.length(), minSpeed, speed)


func _move_and_bounce() -> void:
	var preCollisionVelocity: Vector2 = velocity
	move_and_slide()

	if get_slide_collision_count() == 0:
		return

	var combinedNormal := Vector2.ZERO
	for i in range(get_slide_collision_count()):
		combinedNormal += get_slide_collision(i).get_normal()
	combinedNormal = combinedNormal.normalized()

	if preCollisionVelocity.dot(combinedNormal) < 0.0:
		velocity = preCollisionVelocity.bounce(combinedNormal)


# Flocking and seek

func steer_towards(desiredDirection: Vector2) -> Vector2:
	var desiredVelocity: Vector2 = desiredDirection.normalized() * speed
	return desiredVelocity - velocity


func separation(population: Array) -> Vector2:
	var avoidanceVector := Vector2.ZERO
	var neighborCount: int = 0
	var sepRadiusSq: float = separationRadius * separationRadius

	for boid in population:
		if boid != self:
			var distSq: float = global_position.distance_squared_to(boid.global_position)
			if distSq > 0.0 and distSq < sepRadiusSq:
				var dist: float = sqrt(distSq)
				avoidanceVector += (boid.global_position - global_position).normalized() / dist
				neighborCount += 1

	if neighborCount > 0:
		return steer_towards(-avoidanceVector)

	return Vector2.ZERO


func alignment(population: Array) -> Vector2:
	var avgVelocity := Vector2.ZERO
	var neighborCount: int = 0
	var percRadiusSq: float = perceptionRadius * perceptionRadius

	for boid in population:
		if boid != self and global_position.distance_squared_to(boid.global_position) < percRadiusSq:
			avgVelocity += boid.velocity
			neighborCount += 1

	if neighborCount > 0:
		return steer_towards(avgVelocity / neighborCount)

	return Vector2.ZERO


func cohesion(population: Array) -> Vector2:
	var centerOfMass := Vector2.ZERO
	var neighborCount: int = 0
	var percRadiusSq: float = perceptionRadius * perceptionRadius

	for boid in population:
		if boid != self and global_position.distance_squared_to(boid.global_position) < percRadiusSq:
			centerOfMass += boid.global_position
			neighborCount += 1

	if neighborCount > 0:
		var directionToCenter: Vector2 = (centerOfMass / neighborCount) - global_position
		return steer_towards(directionToCenter)

	return Vector2.ZERO


func repel_other_clusters(otherCentroids: Array[Vector2]) -> Vector2:
	var force := Vector2.ZERO
	var repelRadiusSq: float = (perceptionRadius * 1.5) * (perceptionRadius * 1.5)

	for c in otherCentroids:
		var distSq: float = global_position.distance_squared_to(c)
		if distSq > 0.0 and distSq < repelRadiusSq:
			var dist: float = sqrt(distSq)
			force += (global_position - c).normalized() / dist

	if force.length_squared() > 0.0:
		return steer_towards(force)

	return Vector2.ZERO


func seek(targetPos: Vector2) -> Vector2:
	return steer_towards(targetPos - global_position)
