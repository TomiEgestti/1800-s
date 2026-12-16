extends Node3D

@export var target: Node3D
@export var follow_speed: float = 8.0
@export var offset: Vector3 = Vector3(10.0, 12.0, 10.0)

func _physics_process(delta: float) -> void:
    if target == null:
        return
    var desired_position: Vector3 = target.global_position + offset
    global_position = global_position.lerp(desired_position, follow_speed * delta)
