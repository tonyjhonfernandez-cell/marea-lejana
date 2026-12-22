// Parte sumergida de un personaje: lo que queda bajo la superficie del agua se tiñe
// de azul verdoso y se vuelve semitransparente, con la línea del agua ondulando.
shader_type canvas_item;

uniform float agua_y = 100000.0;  // altura de la superficie del agua (coordenadas globales)

varying vec2 pos_global;

void vertex() {
	pos_global = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float ola = sin(pos_global.x * 0.12 + TIME * 4.0) * 1.6;
	float bajo = smoothstep(agua_y + ola - 0.5, agua_y + ola + 0.5, pos_global.y);
	vec3 agua = c.rgb * vec3(0.32, 0.52, 0.60) + vec3(0.05, 0.17, 0.23);
	c.rgb = mix(c.rgb, agua, bajo * 0.8);
	c.a *= mix(1.0, 0.28, bajo);
	COLOR = c;
}
