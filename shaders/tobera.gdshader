shader_type spatial;
render_mode cull_disabled;

// En metros locales del modelo, con el escape hacia -X. El anillo exterior
// conserva la luz del entorno. Sólo se calienta el interior del conducto.
instance uniform float power : hint_range(0., 1.) = .5;
uniform vec3 exit_center = vec3(-5.38, .085, 0.);
uniform float exit_radius = .386;
varying vec3 duct;

void vertex() {
	duct = (VERTEX - exit_center) * (.386 / exit_radius);
}

void fragment() {
	float r = length(duct.yz);
	float inside = 1. - smoothstep(.376, .395, r);
	float depth = smoothstep(.0, .39, duct.x);
	float ring = smoothstep(.115, .158, r) * (1. - smoothstep(.267, .34, r));
	// El acero toma matices cobrizos y azulados junto al labio de salida.
	vec3 oxide = mix(vec3(.68, .84, 1.17), vec3(1.18, .89, .68), smoothstep(.038, .14, duct.x));
	float rim = 1. - smoothstep(.0, .008, abs(duct.x - .084));
	// Borde de acero limpio, pared interior cubierta de hollín.
	float lip = smoothstep(.39, .41, r) * (1. - smoothstep(.0, .04, duct.x));
	ALBEDO = COLOR.rgb * mix(oxide * (1. - .4 * rim + .18 * lip), vec3(.46), inside);
	METALLIC = mix(1., .08, inside);
	ROUGHNESS = mix(.37 - .13 * lip + .16 * rim, .76, inside);
	// El relieve del cono central y los álabes sigue visible a plena potencia.
	float vanes = smoothstep(.006, .03, COLOR.r);
	float annulus = 1. - smoothstep(.0, .022, abs(r - .244));
	float heat = .015 + depth * depth * (.105 + ring * (.395 + .16 * vanes + .16 * annulus));
	EMISSION = vec3(1., .115 + .22 * power * power, .021 + .032 * power) * inside * power * (.3 + power) * heat;
}
