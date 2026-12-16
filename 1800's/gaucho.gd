extends CharacterBody3D

# ==============================================================================
# 1. CONFIGURACIÓN GENERAL Y CÁMARA
# Valores base de desplazamiento, sprint y giro del gaucho, más referencia a
# la cámara activa para alinear el movimiento del stick a la vista.
# ==============================================================================
@export var speed: float = 9.0
@export var acceleration: float = 24.0
@export var deceleration: float = 22.0
@export var turn_speed: float = 15.0
@export var camera: Camera3D

@export_group("Sprint")
@export var sprint_speed: float = 13.5
@export var sprint_stamina_per_sec: float = 18.0
@export var min_stamina_to_sprint: float = 5.0

# ==============================================================================
# 2. PARÁMETROS DEL ROLL (ESQUIVE CON BOTÓN B)
# Controlan velocidad, duración, enfriamiento, costo de estamina y achatado
# visual temporal durante el placeholder.
# ==============================================================================
@export_group("Roll")
@export var roll_speed: float = 14.0
@export var roll_duration: float = 0.28
@export var roll_cooldown: float = 0.45
@export var roll_stamina_cost: float = 25.0
@export var roll_squash_y: float = 0.55

# ==============================================================================
# 3. PARÁMETROS DEL GOLPE DE FACÓN (BOTÓN X)
# Controlan ventana activa del golpe, enfriamiento, costo de estamina, daño y
# frenado con inercia al atacar.
# ==============================================================================
@export_group("Facon Attack")
@export var attack_duration: float = 0.22
@export var attack_cooldown: float = 0.35
@export var attack_stamina_cost: float = 20.0
@export var attack_damage: float = 25.0
@export var attack_brake_deceleration: float = 28.0

# ==============================================================================
# 4. ESTADO INTERNO Y REFERENCIAS A NODOS / COMPONENTES
# Variables temporales de estados/timers y referencias seguras a nodos hijos
# para mantener desacopladas la salud y la resistencia.
# ==============================================================================
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

var _is_sprinting: bool = false

var _is_rolling: bool = false
var _roll_timer: float = 0.0
var _roll_cooldown_timer: float = 0.0
var _roll_direction: Vector3 = Vector3.ZERO
var _default_scale: Vector3 = Vector3.ONE

var _is_attacking: bool = false
var _attack_timer: float = 0.0
var _attack_cooldown_timer: float = 0.0
var _hit_enemies_this_swing: Array[Node] = []

@onready var _visual: Node3D = get_node_or_null("MeshInstance3D")
@onready var _facon_hitbox: Area3D = get_node_or_null("FacónHitbox")
@onready var _facon_mesh: Node3D = get_node_or_null("FacónHitbox/MeshInstance3D")
@onready var _salud: Node = get_node_or_null("Salud")
@onready var _resistencia: Node = get_node_or_null("Resistencia")

# ==============================================================================
# 5. INICIALIZACIÓN Y BUCLE DE FÍSICAS
# Prepara cámara, escala inicial y hitbox oculta; en _physics_process aplica
# gravedad, actualiza cooldowns, lee entradas y ejecuta el estado activo.
# ==============================================================================
func _ready() -> void:
    if camera == null:
        camera = get_viewport().get_camera_3d()
    if _visual != null:
        _default_scale = _visual.scale
    _set_hitbox_active(false)

func _physics_process(delta: float) -> void:
    if not is_on_floor():
        velocity.y -= gravity * delta
    else:
        velocity.y = 0.0

    if _roll_cooldown_timer > 0.0:
        _roll_cooldown_timer -= delta
    if _attack_cooldown_timer > 0.0:
        _attack_cooldown_timer -= delta

    var stick_input: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
    var move_dir: Vector3 = _camera_relative_direction(stick_input)

    var can_act: bool = not _is_rolling and not _is_attacking

    if Input.is_action_just_pressed("attack") and can_act and _attack_cooldown_timer <= 0.0:
        _is_sprinting = false
        if _consumir_resistencia(attack_stamina_cost):
            _start_attack(move_dir)

    if Input.is_action_just_pressed("roll") and can_act and _roll_cooldown_timer <= 0.0:
        _is_sprinting = false
        if _consumir_resistencia(roll_stamina_cost):
            _start_roll(move_dir)

    if _is_rolling:
        _process_roll(delta)
    elif _is_attacking:
        _process_attack(delta)
    else:
        _process_sprint_toggle(delta, move_dir)
        _process_walk(delta, move_dir)

    move_and_slide()

# ==============================================================================
# 6. INTEGRACIÓN CON COMPONENTES (SALUD Y RESISTENCIA)
# Delega el daño recibido al componente Salud y consulta/gasta estamina en
# el componente Resistencia antes de iniciar o mantener acciones.
# ==============================================================================
func take_damage(amount: float) -> void:
    if _salud != null and _salud.has_method("take_damage"):
        _salud.take_damage(amount)

func _consumir_resistencia(cantidad: float) -> bool:
    if _resistencia == null or not _resistencia.has_method("try_consume"):
        return true
    return _resistencia.try_consume(cantidad)

func _process_sprint_toggle(delta: float, move_dir: Vector3) -> void:
    var is_moving: bool = move_dir.length() > 0.01

    # Si deja de moverse, se corta el sprint automáticamente
    if not is_moving:
        _is_sprinting = false
        return

    # Un toque del stick alterna entre correr y caminar
    if Input.is_action_just_pressed("sprint"):
        if _is_sprinting:
            _is_sprinting = false
        else:
            var has_enough: bool = true
            if _resistencia != null and _resistencia.has_method("tiene_stamina"):
                has_enough = _resistencia.tiene_stamina(min_stamina_to_sprint)
            if has_enough:
                _is_sprinting = true

    # Mientras está esprintando, gasta resistencia por segundo
    if _is_sprinting:
        var cost_this_frame: float = sprint_stamina_per_sec * delta
        if not _consumir_resistencia(cost_this_frame):
            _is_sprinting = false

# ==============================================================================
# 7. LÓGICA DEL GOLPE DE FACÓN
# Orienta el golpe hacia la dirección del stick (si hay entrada), frena con
# inercia en el suelo, activa la hitbox/malla y aplica daño una vez por
# objetivo alcanzado durante el tajo.
# ==============================================================================
func _start_attack(move_dir: Vector3) -> void:
    _is_attacking = true
    _attack_timer = attack_duration
    _attack_cooldown_timer = attack_duration + attack_cooldown
    _hit_enemies_this_swing.clear()

    if move_dir.length() > 0.01:
        rotation.y = atan2(move_dir.x, move_dir.z)

    _set_hitbox_active(true)

func _process_attack(delta: float) -> void:
    _attack_timer -= delta

    # Frena bruscamente pero conserva un breve deslizamiento por inercia
    velocity.x = move_toward(velocity.x, 0.0, attack_brake_deceleration * delta)
    velocity.z = move_toward(velocity.z, 0.0, attack_brake_deceleration * delta)

    if _facon_hitbox != null:
        for body in _facon_hitbox.get_overlapping_bodies():
            if body != self and body not in _hit_enemies_this_swing:
                _hit_enemies_this_swing.append(body)
                if body.has_method("take_damage"):
                    body.take_damage(attack_damage)

    if _attack_timer <= 0.0:
        _end_attack()

func _end_attack() -> void:
    _is_attacking = false
    _set_hitbox_active(false)

func _set_hitbox_active(active: bool) -> void:
    if _facon_hitbox != null:
        _facon_hitbox.monitoring = active
    if _facon_mesh != null:
        _facon_mesh.visible = active

# ==============================================================================
# 8. LÓGICA DEL ROLL (ESQUIVE)
# Impulsa al gaucho en la dirección del stick (o hacia su frente si está
# quieto) durante roll_duration y restaura su forma visual al terminar.
# ==============================================================================
func _start_roll(move_dir: Vector3) -> void:
    _is_rolling = true
    _roll_timer = roll_duration
    _roll_cooldown_timer = roll_duration + roll_cooldown

    if move_dir.length() > 0.01:
        _roll_direction = move_dir.normalized()
        rotation.y = atan2(_roll_direction.x, _roll_direction.z)
    else:
        _roll_direction = (-global_transform.basis.z).normalized()
        _roll_direction.y = 0.0
        if _roll_direction.length() > 0.001:
            _roll_direction = _roll_direction.normalized()

    if _visual != null:
        _visual.scale = Vector3(_default_scale.x, _default_scale.y * roll_squash_y, _default_scale.z)

func _process_roll(delta: float) -> void:
    _roll_timer -= delta
    velocity.x = _roll_direction.x * roll_speed
    velocity.z = _roll_direction.z * roll_speed

    if _roll_timer <= 0.0:
        _end_roll()

func _end_roll() -> void:
    _is_rolling = false
    if _visual != null:
        _visual.scale = _default_scale

# ==============================================================================
# 9. CAMINATA / SPRINT Y ORIENTACIÓN RELATIVA A LA CÁMARA
# Acelera/frena suavemente en el plano horizontal, gira el personaje hacia su
# dirección de avance y convierte el vector del stick según la orientación de
# la Camera3D.
# ==============================================================================
func _process_walk(delta: float, move_dir: Vector3) -> void:
    var active_speed: float = sprint_speed if _is_sprinting else speed
    var target_vx: float = move_dir.x * active_speed
    var target_vz: float = move_dir.z * active_speed
    var rate: float = acceleration if move_dir.length() > 0.01 else deceleration

    velocity.x = move_toward(velocity.x, target_vx, rate * delta)
    velocity.z = move_toward(velocity.z, target_vz, rate * delta)

    if move_dir.length() > 0.01:
        var desired_yaw: float = atan2(move_dir.x, move_dir.z)
        rotation.y = lerp_angle(rotation.y, desired_yaw, turn_speed * delta)

func _camera_relative_direction(stick: Vector2) -> Vector3:
    if stick == Vector2.ZERO:
        return Vector3.ZERO

    if camera == null:
        return Vector3(stick.x, 0.0, stick.y).normalized()

    var forward: Vector3 = -camera.global_transform.basis.z
    forward.y = 0.0
    forward = forward.normalized()

    var right: Vector3 = camera.global_transform.basis.x
    right.y = 0.0
    right = right.normalized()

    var dir: Vector3 = (right * stick.x) + (forward * stick.y)
    if dir.length() > 1.0:
        dir = dir.normalized()
    return dir
