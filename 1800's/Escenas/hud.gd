extends CanvasLayer

@export var gaucho_path: NodePath

@onready var _barra_vida: ProgressBar = get_node_or_null("MarginContainer/VBoxContainer/BarraVida")
@onready var _barra_resistencia: ProgressBar = get_node_or_null("MarginContainer/VBoxContainer/BarraResistencia")

func _ready() -> void:
    var gaucho: Node = _resolver_gaucho()
    if gaucho == null:
        return
    conectar_a_gaucho(gaucho)

func _resolver_gaucho() -> Node:
    if gaucho_path != NodePath():
        return get_node_or_null(gaucho_path)
    # Busca "Gaucho" en la escena actual si no asignaste la ruta a mano
    var root: Node = get_tree().current_scene
    if root != null:
        return root.find_child("Gaucho", true, false)
    return null

func conectar_a_gaucho(gaucho: Node) -> void:
    var salud: Node = gaucho.get_node_or_null("Salud")
    if salud != null and salud.has_signal("salud_cambiada"):
        if not salud.salud_cambiada.is_connected(_on_salud_cambiada):
            salud.salud_cambiada.connect(_on_salud_cambiada)
        if "vida_actual" in salud and "vida_maxima" in salud:
            _on_salud_cambiada(salud.vida_actual, salud.vida_maxima)

    var resistencia: Node = gaucho.get_node_or_null("Resistencia")
    if resistencia != null and resistencia.has_signal("stamina_cambiada"):
        if not resistencia.stamina_cambiada.is_connected(_on_stamina_cambiada):
            resistencia.stamina_cambiada.connect(_on_stamina_cambiada)
        if "stamina_actual" in resistencia and "stamina_maxima" in resistencia:
            _on_stamina_cambiada(resistencia.stamina_actual, resistencia.stamina_maxima)

func _on_salud_cambiada(actual: float, maxima: float) -> void:
    if _barra_vida == null:
        return
    _barra_vida.max_value = maxima
    _barra_vida.value = actual

func _on_stamina_cambiada(actual: float, maxima: float) -> void:
    if _barra_resistencia == null:
        return
    _barra_resistencia.max_value = maxima
    _barra_resistencia.value = actual
