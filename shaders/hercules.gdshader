shader_type spatial;
render_mode unshaded, cull_back;
#include "res://shaders/cielo_austral.gdshaderinc"

// Vidrio oscuro sobre el volumen cerrado del morro. El reflejo cambia
// con la vista y toma el mismo horizonte que las cabinas de los jets.
void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW,n);
	float edge = pow(1. - clamp(dot(VIEW,n),0.,1.), 3.);
	vec3 sky = austral_sky(ray);
	vec3 sea = mix(vec3(.027,.048,.08), vec3(.31,.4,.44), pow(1. - abs(ray.y), 3.));
	vec3 scene = mix(sea, sky, smoothstep(-.04,.08,ray.y));
	vec3 sun = normalize(vec3(.75,.213,-.61));
	float glint = pow(max(0.,dot(ray,sun)),380.);
	ALBEDO = mix(vec3(.009,.023,.033),scene*vec3(.74,.88,.96),.27+.54*edge)
		+ vec3(1.,.81,.63)*glint;
}
