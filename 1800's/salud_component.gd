class_name salud_component
extends Node

signal salud_cambiada(actual: float, maxima: float)
signal murio

@export var vida_maxima: float = 100.0

var vida_actual: float

func _ready() -> void:
    vida_actual = vida_maxima
    salud_cambiada.emit(vida_actual, vida_maxima)

func take_damage(amount: float) -> void:
    if amount <= 0.0 or vida_actual <= 0.0:
        return
    vida_actual = maxf(vida_actual - amount, 0.0)
    salud_cambiada.emit(vida_actual, vida_maxima)
    if vida_actual <= 0.0:
        murio.emit()

func curar(amount: float) -> void:
    if amount <= 0.0 or vida_actual <= 0.0:
        return
    vida_actual = minf(vida_actual + amount, vida_maxima)
    salud_cambiada.emit(vida_actual, vida_maxima)
