class_name ArmaData
extends Resource

enum TipoArma {
	UNA_MANO,
	DOS_MANOS,
	DISTANCIA,
	SECUNDARIA
}

@export_group("Identidad y Tipo")
@export var id: StringName = &""
@export var nombre: String = "Facón Criollo"
@export var tipo: TipoArma = TipoArma.UNA_MANO

@export_group("Combate Base")
@export var danio: float = 25.0
@export var costo_stamina: float = 20.0
@export var duracion_ataque: float = 0.22
@export var cooldown_ataque: float = 0.35
@export var freno_inercia: float = 28.0

@export_group("Mejoras (Futuro)")
@export var nivel_maximo: int = 5
@export var danio_por_nivel: float = 5.0
