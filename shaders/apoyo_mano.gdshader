shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, fog_disabled;

// Centros de las yemas en metros, con origen en el tablero bajo la muñeca.
uniform vec3 dedos[5];
uniform float apoyo = 1.;
varying vec2 point;

void vertex() {
	point = VERTEX.xz;
}

float shadow(vec2 a, vec2 b, float radius) {
	vec2 axis = b - a;
	float t = clamp(dot(point - a, axis) / max(dot(axis, axis), 0.000001), 0.0, 1.0);
	return 1.0 - smoothstep(0.0, radius, length(point - a - axis * t));
}

void fragment() {
	vec2 middle = dedos[2].xz;
	float palm = shadow(middle * .12, middle * .57, .089);
	float fingers = 0.0;
	for (int i = 0; i < 5; i++) {
		vec2 tip = dedos[i].xz;
		float contact = 1.0 - smoothstep(.009, .021, dedos[i].y);
		vec2 knuckle = mix(middle * .45, tip * .63, .80);
		float pad = 1.0-smoothstep(.004,.019,length(point-tip));
		float finger = shadow(knuckle,tip,.025);
		fingers = max(fingers, .33*finger + contact*(.47*finger+.55*pad));
	}
	ALBEDO = vec3(.008, .005, .004);
	ALPHA = apoyo * (.41 * palm + .47 * fingers) * smoothstep(-.032, .015, point.y);
}
