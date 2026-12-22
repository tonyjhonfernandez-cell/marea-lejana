// Agua animada sobre el fondo pintado.
// Máscara: rojo = mar abierto, verde = pozas, azul = profundidad de la zona que cubre la marea.
// Todo se calcula en píxeles de la textura, así se ve igual en mapas chicos y grandes.
shader_type canvas_item;

uniform sampler2D mascara : filter_linear;
uniform float fuerza_mar = 1.8;    // 0 = agua quieta (Ajustes)
uniform float fuerza_pozas = 0.7;
uniform float inundacion = 0.0;    // 0 = marea baja, 1 = marea alta

void fragment() {
	vec2 tam = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 p = UV * tam;
	vec4 m = texture(mascara, UV);
	float anim = step(0.01, fuerza_mar);
	// Olas que lamen la orilla: el borde del agua avanza y retrocede cada pocos segundos
	float vaiven = 0.07 * (0.5 + 0.5 * sin(TIME * 0.85 + p.x * 0.0035)) * anim;
	float nivel = 1.0 - inundacion - vaiven;
	float cubierto = smoothstep(nivel, nivel + 0.06, m.b) * step(0.02, m.b);
	// Ondulación del agua (en píxeles): más fuerte en el mar abierto
	float amp = m.r * fuerza_mar * 2.2 + m.g * fuerza_pozas * 1.5 + cubierto * 1.6 * anim;
	vec2 onda = vec2(sin(p.y / 9.0 + TIME * 2.1) + 0.6 * sin(p.x / 23.0 + TIME * 1.3),
	                 cos(p.x / 13.0 + TIME * 1.7) + 0.5 * sin(p.y / 31.0 - TIME * 1.1)) * amp;
	vec2 uv2 = UV + onda * TEXTURE_PIXEL_SIZE;
	vec4 m2 = texture(mascara, uv2);
	vec2 uv = (m2.r + m2.g + cubierto) > 0.4 ? uv2 : UV;
	vec4 c = texture(TEXTURE, uv);
	// Agua de la marea y del vaivén sobre la arena: se ve el fondo, teñido de azul verdoso
	vec3 agua = c.rgb * vec3(0.55, 0.78, 0.84) + vec3(0.05, 0.17, 0.22);
	c.rgb = mix(c.rgb, agua, cubierto * 0.7);
	// Espuma blanca en el borde del agua que avanza
	float borde = (1.0 - smoothstep(0.0, 0.03, abs(m.b - nivel))) * step(0.02, m.b);
	float ola = 0.55 + 0.45 * sin(TIME * 3.0 + p.x / 7.0 + p.y / 11.0);
	c.rgb = mix(c.rgb, vec3(0.93, 0.97, 0.98), borde * ola * 0.8);
	// Crestas de luz que avanzan hacia la orilla y destellos del sol en el mar
	float cresta = smoothstep(0.82, 1.0, sin(p.y / 18.0 - TIME * 1.6 + sin(p.x / 60.0) * 1.5));
	c.rgb += vec3(0.07, 0.09, 0.10) * cresta * m.r * anim;
	float brillo = sin(p.x / 3.1 + TIME * 3.1) * sin(p.y / 4.3 - TIME * 2.3);
	c.rgb += vec3(0.12, 0.14, 0.15) * smoothstep(0.94, 1.0, brillo) * (m.r + 0.5 * m.g + 0.5 * cubierto) * anim;
	COLOR = c;
}
