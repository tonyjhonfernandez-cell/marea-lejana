// Agua animada sobre el fondo pintado.
// Máscara: rojo = mar abierto, verde = pozas, azul = profundidad de la zona que cubre la marea.
shader_type canvas_item;

uniform sampler2D mascara : filter_linear;
uniform float fuerza_mar = 1.8;
uniform float fuerza_pozas = 0.7;
uniform float inundacion = 0.0;  // 0 = marea baja, 1 = marea alta

void fragment() {
	vec4 m = texture(mascara, UV);
	float nivel = 1.0 - inundacion;
	float cubierto = smoothstep(nivel, nivel + 0.18, m.b) * step(0.02, m.b);
	float amp = m.r * fuerza_mar + m.g * fuerza_pozas + cubierto * 1.3;
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec2 onda = vec2(sin(UV.y * 210.0 + TIME * 2.1) + 0.5 * sin(UV.x * 90.0 + TIME * 1.3),
	                 cos(UV.x * 160.0 + TIME * 1.7)) * amp * px;
	vec4 m2 = texture(mascara, UV + onda);
	vec2 uv = (m2.r + m2.g + cubierto) > 0.4 ? UV + onda : UV;
	vec4 c = texture(TEXTURE, uv);
	// Agua de marea: la roca se ve por debajo, teñida de azul verdoso
	vec3 agua = c.rgb * vec3(0.45, 0.70, 0.78) + vec3(0.06, 0.20, 0.27);
	c.rgb = mix(c.rgb, agua, cubierto * 0.78);
	// Espuma en el borde del agua que avanza
	float borde = (1.0 - smoothstep(0.0, 0.035, abs(m.b - nivel))) * step(0.02, m.b) * step(0.02, inundacion);
	float ola = 0.6 + 0.4 * sin(TIME * 3.0 + UV.x * 420.0 + UV.y * 260.0);
	c.rgb = mix(c.rgb, vec3(0.90, 0.96, 0.97), borde * ola * 0.85);
	float brillo = sin(UV.x * 1100.0 + TIME * 3.1) * sin(UV.y * 820.0 - TIME * 2.3);
	c.rgb += vec3(0.10, 0.13, 0.14) * smoothstep(0.93, 1.0, brillo) * (m.r + 0.5 * m.g + 0.6 * cubierto);
	COLOR = c;  // COLOR ya trae la textura multiplicada; se reemplaza por la muestra ondulada
}
