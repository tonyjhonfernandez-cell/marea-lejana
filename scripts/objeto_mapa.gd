extends Node2D
## Objeto fijo del mapa: palmeras, rocas, arbustos, ramas, piedras, restos del barco y el cofre.
## Los que se pueden recoger desaparecen y vuelven a aparecer al pasar los días.

var tipo := "roca"
var id_mapa := ""
var _t := 0.0
var _fase := 0.0

## Qué da cada tipo al recogerlo: [id, cantidad] y si vuelve a aparecer.
const BOTIN := {
	"palmera": {"da": [["coco", 1], ["hojas", 2]], "accion": "Sacudir la palmera", "reaparece": true},
	"arbusto": {"da": [["fibra", 2]], "accion": "Arrancar fibra", "reaparece": true},
	"ramas": {"da": [["rama", 2]], "accion": "Recoger ramas", "reaparece": true},
	"piedras": {"da": [["piedra", 2]], "accion": "Recoger piedras", "reaparece": true},
	"restos": {"da": [["tabla", 2], ["rama", 1]], "accion": "Revisar restos del barco", "reaparece": true},
	"cofre": {"da": [["galleta", 3], ["cuerda", 1], ["tabla", 2]], "accion": "Abrir el cofre del barco", "reaparece": false},
}


func configurar(p_tipo: String, p_id: String, pos: Vector2) -> void:
	tipo = p_tipo
	id_mapa = p_id
	position = pos
	_fase = randf() * TAU
	if tipo in ["palmera", "roca"]:
		var cuerpo := StaticBody2D.new()
		var forma := CollisionShape2D.new()
		var circulo := CircleShape2D.new()
		circulo.radius = 14.0 if tipo == "palmera" else 30.0
		forma.shape = circulo
		forma.position = Vector2(0, -4)
		cuerpo.add_child(forma)
		add_child(cuerpo)
	if BOTIN.has(tipo):
		add_to_group("interactuable")


func _process(delta: float) -> void:
	_t += delta
	if tipo == "palmera":
		queue_redraw()


func disponible() -> bool:
	if not BOTIN.has(tipo):
		return false
	if not Juego.recolectados.has(id_mapa):
		return true
	var info: Dictionary = BOTIN[tipo]
	if not bool(info["reaparece"]):
		return false
	var dia_recogido := int(Juego.recolectados[id_mapa])
	return Juego.dia_actual() - dia_recogido >= int(Datos.valor("dias_para_reaparecer", 1))


## Las palmeras y el cofre siguen visibles aunque ya se hayan usado.
func actualizar_visibilidad() -> void:
	if tipo in ["palmera", "cofre", "roca"]:
		visible = true
		queue_redraw()
	else:
		visible = disponible()


func texto_accion() -> String:
	if not disponible():
		return ""
	return str((BOTIN[tipo] as Dictionary)["accion"])


func interactuar(_mundo: Node) -> void:
	if not disponible():
		return
	var info: Dictionary = BOTIN[tipo]
	var recibido: Array[String] = []
	for par: Array in info["da"]:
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
	if tipo == "cofre":
		Juego.registrar("casco")
		Juego.flags["cofre_abierto"] = true
	Juego.avisar("Conseguiste: " + ", ".join(recibido))
	actualizar_visibilidad()


func _draw() -> void:
	var extra := {}
	if tipo == "palmera":
		extra = {"cocos": disponible(), "fase": _fase}
	elif tipo == "cofre":
		extra = {"abierto": not disponible()}
	Dibujo.dibujar(self, tipo, _t, extra)
