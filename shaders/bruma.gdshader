shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;

// Bruma marina de baja altura. Reconstruir el tramo visible de cada rayo
// antes de componer el cristal y el HUD. Forward+ usa profundidad inversa.
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D banks : repeat_enable, filter_linear_mipmap;
uniform sampler2D clouds : filter_linear, repeat_disable;
uniform float cloud_range_m;
uniform float upper;
uniform float meters = 4.;
uniform float weather : hint_range(0., 1.);
uniform float drift;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1., 1.);
}

void fragment() {
	float z = textureLod(depth_map, SCREEN_UV, 0.).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2. - 1., z, 1.);
	vec3 ray = mat3(INV_VIEW_MATRIX) * normalize(view.xyz);
	float dist = length(view.xyz) / max(view.w, .00001);
	vec3 eye = CAMERA_POSITION_WORLD + vec3(drift, 0., 0.);
	// Concentrar el muestreo entre el mar y el techo de la capa.
	float top = mix(112., 156., weather);
	// La profundidad ya corta el rayo en la superficie del mar.
	float ceiling = (top - eye.y) / (abs(ray.y) < .0001 ? .0001 : ray.y);
	float start = ray.y < 0. ? max(12., ceiling) : 12.;
	float end = min(min(dist, 1700.), ray.y < 0. ? 1700. : ceiling);
	float thickness = 0.;
	if (end > start) {
		// Intervalos fijos y más cortos cerca del piloto. Ver el buque o la costa
		// detrás de un banco no debe desplazar el muestreo de todo el rayo.
		float near = 12.;
		for (int i = 1; i <= 6; i++) {
			float far = 12. + 47. * float(i * i);
			float a = max(start, near);
			float b = min(end, far);
			near = far;
			vec3 p = eye + ray * ((a + b) * .5);
			vec2 uv = p.zx * vec2(.00045, .00024) + p.y * vec2(.00061, .00133);
			vec3 noise = textureLod(banks, uv, 1.).rgb;
			float bank = smoothstep(.28, .78, noise.r + .35 * (noise.g - .5));
			float cap = mix(.47, 1., noise.b);
			float height = 1. - smoothstep(.0, cap, p.y / top);
			thickness += max(0., b-a) * (.14 + bank) * height;
		}
		thickness *= mix(.00124, .0043, weather);
	}
	// Dispersión lejana, con luz más cálida hacia la abertura entre nubes.
	float horizon = exp(-7. * abs(ray.y));
	float sun = pow(max(dot(ray, normalize(vec3(.75,.213,-.61))), 0.), 7.);
	float far_air = min(dist, 3300.) * horizon * mix(.000164, .00045, weather);
	vec3 mist = mix(vec3(.46,.54,.59), vec3(.87,.70,.49), sun);
	mist = mix(mist, vec3(.285,.35,.407), .8 * weather);
	float fog = (1. - exp(-thickness - far_air)) * smoothstep(12., 68., dist);
	// La profundidad del cuadro limita las nubes en cada píxel. El avión
	// cercano queda delante y las nubes lejanas se funden con la bruma.
	vec2 step_uv = .5 / vec2(textureSize(clouds,0));
	vec4 cloud = .25*(textureLod(clouds,SCREEN_UV-step_uv,0.)+textureLod(clouds,SCREEN_UV+step_uv,0.)
		+ textureLod(clouds,SCREEN_UV+vec2(-step_uv.x,step_uv.y),0.)
		+ textureLod(clouds,SCREEN_UV+vec2(step_uv.x,-step_uv.y),0.));
	vec3 lighting = cloud.rgb / max(cloud.a,.004);
	float cloud_m = lighting.z * lighting.z * cloud_range_m;
	float visibility = smoothstep(.35*cloud_m,1.08*cloud_m+1.,dist*meters);
	float alpha = cloud.a * visibility * smoothstep(15.,72.,dist*meters);
	vec3 bank = mix(vec3(.053,.07,.102),vec3(.37,.41,.46),lighting.x);
	bank += vec3(1.,.63,.29)*lighting.y*lighting.y*(.51+.52*sun);
	bank *= 1. + vec3(.39,.14,-.11)*sun;
	bank *= 1. - .39*weather;
	bank += upper*vec3(.35,.34,.30)*(.29+lighting.x);
	bank = mix(bank,mist,.63*smoothstep(mix(800.,3600.,upper),mix(5000.,20500.,upper),cloud_m));
	ALPHA = fog + (1.-fog)*alpha;
	ALBEDO = (mist*fog + bank*((1.-fog)*alpha)) / max(ALPHA,.0001);
}
