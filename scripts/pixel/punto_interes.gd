extends Node2D
## Punto del mapa pintado con el que se puede interactuar (barriles, madera, mariscos, la cueva...).
## Si tiene un "parche", al recogerlo se tapa el objeto pintado para que desaparezca.

var id_mapa := ""
var accion := ""
var botin: Array = []          ## [[id, cantidad], ...]
var reaparece := false
var mensaje := ""              ## Para puntos que solo muestran un texto
var parche: Sprite2D
var radio := 62.0
var solo_mirar := false         ## Si Inés no se agacha (mirar, entrar...)
var nivel := 0                 ## 1 = está sobre la cubierta del barco
var requiere := ""             ## "cortante", "hacha", "antorcha", "lanza"...
var aviso_requiere := ""
var objetivo := ""             ## Objetivo de la historia que cumple al usarlo
var es_resto := false          ## Cuenta para "Revisa los restos del barco"
var sprite: Node2D             ## Dibujo que desaparece al vaciarlo (cajas, barriles)
var al_usar: Callable          ## Acción especial en lugar del botín
var zona_ref: Node


func _ready() -> void:
	add_to_group("interactuable")
	actualizar()


func disponible() -> bool:
	if botin.is_empty():
		return true
	if not Juego.recolectados.has(id_mapa):
		return true
	if not reaparece:
		return false
	return Juego.dia_actual() - int(Juego.recolectados[id_mapa]) >= int(Datos.valor("dias_para_reaparecer", 1))


func actualizar() -> void:
	if parche != null:
		parche.visible = not disponible()
	if sprite != null:
		sprite.visible = disponible()


func nivel_requerido() -> int:
	return nivel


func _tiene_requisito() -> bool:
	match requiere:
		"":
			return true
		"cortante":
			return Juego.tiene_cortante()
		"marea_baja":
			return zona_ref == null or not bool(zona_ref.call("cubierto_por_marea", position))
	return Juego.contar(requiere) > 0


func texto_accion() -> String:
	if not disponible():
		return ""
	if id_mapa == "cueva":
		return "Entrar a la cueva"
	return accion


func interactuar(_zona: Node) -> void:
	if not disponible():
		return
	if not _tiene_requisito():
		Juego.avisar(aviso_requiere if aviso_requiere != "" else "Te falta algo para hacer esto.")
		return
	if al_usar.is_valid():
		al_usar.call(self)
		return
	if id_mapa == "cueva":
		if Juego.contar("antorcha") > 0:
			Juego.avisar("La antorcha ilumina grabados antiguos en la pared... (la cueva llegará pronto)")
		else:
			Juego.avisar("Está demasiado oscuro. Necesitas una antorcha.")
		return
	if botin.is_empty():
		Juego.avisar(mensaje)
		if objetivo != "":
			Juego.completar(objetivo)
		return
	var recibido: Array[String] = []
	for par: Array in botin:
		var id: String = par[0]
		var cant: int = par[1]
		var sobra := Juego.agregar(id, cant)
		if sobra < cant:
			recibido.append("%s x%d" % [Datos.nombre(id), cant - sobra])
	if recibido.is_empty():
		Juego.avisar("La mochila está llena.")
		return
	Juego.recolectados[id_mapa] = Juego.dia_actual()
	Juego.registrar("recolectado", recibido.size())
	Juego.avisar("Conseguiste: " + ", ".join(recibido))
	if mensaje != "":
		Juego.avisar(mensaje)
	if es_resto and not Juego.flags.has("resto_" + id_mapa):
		Juego.flags["resto_" + id_mapa] = true
		Juego.contar_resto()
	if objetivo != "":
		Juego.completar(objetivo)
	actualizar()
