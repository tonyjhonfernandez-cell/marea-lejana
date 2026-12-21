extends Node
## Carga los datos editables del juego (objetos, recetas y configuración) desde /datos.

var objetos: Dictionary = {}
var recetas: Array[Dictionary] = []
var config: Dictionary = {}


func _ready() -> void:
	objetos = _leer_json("res://datos/objetos.json") as Dictionary
	config = _leer_json("res://datos/config.json") as Dictionary
	var lista: Array = _leer_json("res://datos/recetas.json") as Array
	recetas.clear()
	for r: Variant in lista:
		recetas.append(r as Dictionary)


func _leer_json(ruta: String) -> Variant:
	var texto := FileAccess.get_file_as_string(ruta)
	if texto.is_empty():
		push_error("No se pudo leer " + ruta)
		return {}
	var dato: Variant = JSON.parse_string(texto)
	if dato == null:
		push_error("JSON inválido en " + ruta)
		return {}
	return dato


## Devuelve los datos de un objeto (o un diccionario vacío si no existe).
func objeto(id: String) -> Dictionary:
	if objetos.has(id):
		return objetos[id] as Dictionary
	return {}


func nombre(id: String) -> String:
	var o := objeto(id)
	return str(o.get("nombre", id))


func valor(clave: String, por_defecto: float) -> float:
	return float(config.get(clave, por_defecto))


func receta(id: String) -> Dictionary:
	for r: Dictionary in recetas:
		if str(r.get("id", "")) == id:
			return r
	return {}
