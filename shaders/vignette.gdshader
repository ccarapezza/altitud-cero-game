shader_type canvas_item;
// Efecto de las G en el piloto: el greyout cierra la visión desde los bordes (túnel),
// el blackout la tapa entera; el redout tiñe de rojo (G negativas).

uniform float veil : hint_range(0.0, 1.0) = 0.0;     // greyout → blackout
uniform float redout : hint_range(0.0, 1.0) = 0.0;   // G negativas

void fragment() {
	float d = distance(UV, vec2(0.5));
	// El radio de visión clara se achica con las G (túnel que se cierra).
	float clear = mix(0.85, -0.1, veil);
	float a = smoothstep(clear, clear + 0.25, d) * step(0.001, veil);
	vec3 col = vec3(0.0);
	float ra = redout * 0.6;
	if (ra > a) {
		col = vec3(0.55, 0.0, 0.0);
		a = ra;
	}
	COLOR = vec4(col, clamp(a, 0.0, 1.0));
}
