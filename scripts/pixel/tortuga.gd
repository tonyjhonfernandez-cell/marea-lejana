extends Node2D
## Tortuga marina: sale del mar, cruza la arena muy despacio y vuelve al agua. Verla anima a Inés.

var zona: Node
var radio := 80.0
var solo_mirar := true
var _t := 0.0
var _destino := Vector2.ZERO
var _sprites: Array[Sprite2D] = []
var _espera := 0.0


func configurar(pivote: Vector2) -> void:
	add_to_group("interactuable")
	for k in 2:
		var s := Sprite2D.new()
		s.texture = load("res://arte/zonas/playa/props/tortuga%d.png" % k) as Texture2D
		s.centered = false
		s.offset = -pivote
		s.visible = k == 0
		add_child(s)
		_sprites.append(s)
	_destino = position + Vector2(-160, -120)


func _process(delta: float) -> void:
	_t += delta
	if _espera > 0.0:
		_espera -= delta
		return
	var antes := position
	position = position.move_toward(_destino, 9.0 * delta)
	if position.distance_to(_destino) < 2.0:
		# Va y viene entre la arena y la orilla
		_destino = position + (Vector2(150, 130) if _destino.y < 900.0 else Vector2(-150, -130))
		_espera = randf_range(3.0, 7.0)
	var paso := int(_t * 2.0) % 2
	var moviendo := position.distance_to(antes) > 0.001
	_sprites[0].visible = paso == 0 or not moviendo
	_sprites[1].visible = paso == 1 and moving_ok(moviendo)
	scale = Vector2((-1.0 if _destino.x > position.x else 1.0) * 0.6, 0.6)  # ~1 m de caparazón


func moving_ok(m: bool) -> bool:
	return m


func texto_accion() -> String:
	return "Observar la tortuga"


func interactuar(_zona: Node) -> void:
	var clave := "tortuga_dia"
	if int(Juego.flags.get(clave, 0)) != Juego.dia_actual():
		Juego.flags[clave] = Juego.dia_actual()
		Juego.cambiar("animo", 8.0)
		Juego.avisar("Una tortuga verde avanza con calma hacia el mar. Inés sonríe por primera vez desde el naufragio.")
	else:
		Juego.avisar("La tortuga sigue a lo suyo, sin prisa.")
