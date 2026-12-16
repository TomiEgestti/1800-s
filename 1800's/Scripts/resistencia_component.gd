class_name ResistenciaComponent
extends Node

signal stamina_cambiada(actual: float, maxima: float)
signal stamina_insuficiente(requerida: float)

@export var stamina_maxima: float = 100.0
@export var tasa_regeneracion: float = 22.0
@export var demora_regeneracion: float = 0.65

var stamina_actual: float
var _demora_timer: float = 0.0

func _ready() -> void:
    stamina_actual = stamina_maxima
    stamina_cambiada.emit(stamina_actual, stamina_maxima)

func _process(delta: float) -> void:
    if _demora_timer > 0.0:
        _demora_timer -= delta
        return

    if stamina_actual < stamina_maxima:
        stamina_actual = minf(stamina_actual + tasa_regeneracion * delta, stamina_maxima)
        stamina_cambiada.emit(stamina_actual, stamina_maxima)

func tiene_stamina(cantidad: float) -> bool:
    return stamina_actual >= cantidad

func try_consume(cantidad: float) -> bool:
    if cantidad <= 0.0:
        return true
    if stamina_actual < cantidad:
        stamina_insuficiente.emit(cantidad)
        return false

    stamina_actual = maxf(stamina_actual - cantidad, 0.0)
    _demora_timer = demora_regeneracion
    stamina_cambiada.emit(stamina_actual, stamina_maxima)
    return true

func restaurar(cantidad: float) -> void:
    if cantidad <= 0.0:
        return
    stamina_actual = minf(stamina_actual + cantidad, stamina_maxima)
    stamina_cambiada.emit(stamina_actual, stamina_maxima)
