shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled;
#include "res://shaders/cielo_austral.gdshaderinc"

void fragment() {
	vec3 n = normalize(NORMAL);
	float grazing = 1. - clamp(dot(VIEW, n), 0., 1.);
	float fresnel = pow(grazing, 2.85);
	vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, n);
	vec3 ocean = mix(vec3(.036, .078, .10), vec3(.31, .42, .47), pow(max(0., 1. - abs(ray.y)), 3.));
	vec3 reflection = mix(ocean, austral_sky(ray), smoothstep(-.045, .02, ray.y));
	// Destello localizado en el sol de la panorámica, más ancho a contraluz.
	float sun = max(0., dot(ray, normalize(vec3(.75, .213, -.61))));
	float glint = pow(sun, 470.) + .18 * pow(sun, 40.);
	ALBEDO = mix(vec3(.035, .135, .18), reflection, .59 + .41 * fresnel);
	ALBEDO += vec3(1., .83, .55) * glint;
	ALPHA = clamp(.23 + .56 * fresnel + .52 * glint, .0, .89);
}
