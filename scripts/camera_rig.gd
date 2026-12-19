class_name CameraRig
extends Node3D
## Câmera de ombro. O braço de mola (SpringArm3D) encolhe quando há parede ou
## obstáculo atrás do jogador, então a câmera nunca atravessa o cenário.

var target: Player
var game = null
var yaw := 0.0
var pitch := 0.15          # positivo = olhando para baixo
var shake := 0.0
var pitch_node: Node3D
var arm: SpringArm3D
var cam: Camera3D


func setup(p: Player, g) -> void:
	target = p
	game = g
	yaw = p.yaw
	pitch_node = Node3D.new()
	add_child(pitch_node)
	arm = SpringArm3D.new()
	arm.spring_length = 3.4
	arm.margin = 0.2
	arm.collision_mask = 1
	var sh := SphereShape3D.new()
	sh.radius = 0.22
	arm.shape = sh
	pitch_node.add_child(arm)
	cam = Camera3D.new()
	cam.fov = float(Save.data.settings.fov)
	cam.near = 0.05
	cam.far = 400.0
	arm.add_child(cam)
	cam.current = true
	arm.add_excluded_object(p.get_rid())
	global_position = _anchor()


func _anchor() -> Vector3:
	var rt := Vector3(-cos(yaw), 0, sin(yaw))
	return target.global_position + Vector3(0, 1.45, 0) + rt * 0.55


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var s: float = Save.data.settings.sens
		var inv := -1.0 if Save.data.settings.invert_y else 1.0
		yaw -= e.relative.x * 0.0024 * s
		pitch = clampf(pitch + e.relative.y * 0.0021 * s * inv, -0.75, 1.05)


func _process(delta: float) -> void:
	if target == null:
		return
	var s: float = Save.data.settings.sens
	var rx := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
	var ry := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
	if absf(rx) > 0.15:
		yaw -= rx * 2.8 * delta * s
	if absf(ry) > 0.15:
		pitch = clampf(pitch + ry * 1.8 * delta * s * (-1.0 if Save.data.settings.invert_y else 1.0), -0.75, 1.05)
	var want := _anchor()
	if global_position.distance_to(want) > 4.0:
		global_position = want
	else:
		global_position = global_position.lerp(want, 1.0 - exp(-delta * 22.0))
	rotation.y = yaw + PI
	pitch_node.rotation.x = -pitch
	if shake > 0.0 and Save.data.settings.fx:
		cam.h_offset = randf_range(-1.0, 1.0) * shake * 0.012
		cam.v_offset = randf_range(-1.0, 1.0) * shake * 0.012
		shake = maxf(0.0, shake - delta * 30.0)
	else:
		cam.h_offset = 0.0
		cam.v_offset = 0.0
	cam.fov = float(Save.data.settings.fov)


## Ponto que está no centro da tela (onde a mira aponta).
func aim_point() -> Vector3:
	var from := cam.global_position
	var dir := -cam.global_transform.basis.z
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 80.0, 1 | 2, [target.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return from + dir * 80.0
	return hit.position
