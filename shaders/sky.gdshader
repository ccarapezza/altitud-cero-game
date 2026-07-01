shader_type sky;
// Cielo procedural frío-Atlántico con nubes FBM + disco de sol.
// Da referencia visual de orientación/velocidad para el vuelo. Sin assets externos.

uniform vec3 sky_top : source_color = vec3(0.20, 0.34, 0.52);
uniform vec3 sky_horizon : source_color = vec3(0.64, 0.72, 0.76);
uniform vec3 ground_color : source_color = vec3(0.28, 0.38, 0.44);
uniform vec3 cloud_color : source_color = vec3(0.94, 0.95, 0.97);
uniform vec3 cloud_shadow : source_color = vec3(0.50, 0.57, 0.64);
uniform float cloud_coverage : hint_range(0.0, 1.0) = 0.40; // más alto = menos nubes
uniform float cloud_softness : hint_range(0.01, 0.6) = 0.20;
uniform float cloud_scale = 3.0;
uniform float cloud_speed = 0.005;
uniform float sun_size : hint_range(0.999, 0.99999) = 0.9995;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 345.45));
	p += dot(p, p + 34.345);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 5; i++) {
		v += amp * vnoise(p);
		p *= 2.02;
		amp *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = EYEDIR;

	// Gradiente base: horizonte -> cenit, y bajo el horizonte al color de tierra/mar.
	float up = clamp(dir.y, 0.0, 1.0);
	vec3 base = mix(sky_horizon, sky_top, pow(up, 0.5));
	if (dir.y < 0.0) {
		base = mix(sky_horizon, ground_color, clamp(-dir.y * 4.0, 0.0, 1.0));
	}

	// Sol: dirección hacia el sol = -LIGHT0_DIRECTION (la luz viaja desde el sol).
	vec3 sun_dir = vec3(0.0, 1.0, 0.0);
	if (LIGHT0_ENABLED) {
		sun_dir = -LIGHT0_DIRECTION;
		float sd = dot(dir, sun_dir);
		float disk = smoothstep(sun_size, sun_size + 0.0004, sd);
		float glow = pow(max(sd, 0.0), 180.0) * 0.5 + pow(max(sd, 0.0), 8.0) * 0.06;
		base += LIGHT0_COLOR * (disk * 8.0 + glow);
	}

	// Nubes: proyecto la dirección sobre un plano (capa de nubes) y muestreo FBM.
	if (dir.y > 0.015) {
		vec2 uv = dir.xz / dir.y;          // proyección al plano de nubes (comprime hacia el horizonte)
		uv *= cloud_scale * 0.15;
		uv += vec2(TIME * cloud_speed, TIME * cloud_speed * 0.6);
		float n = fbm(uv);
		float cov = smoothstep(cloud_coverage, cloud_coverage + cloud_softness, n);
		// Se desvanecen cerca del horizonte (donde la proyección se estira feo).
		cov *= smoothstep(0.01, 0.10, dir.y);
		// Sombreado simple: zonas densas iluminadas, bordes en sombra.
		vec3 cc = mix(cloud_shadow, cloud_color, smoothstep(cloud_coverage, 1.0, n));
		cc += LIGHT0_COLOR * 0.15 * pow(max(dot(dir, sun_dir), 0.0), 4.0); // tinte del sol
		base = mix(base, cc, cov * 0.92);
	}

	COLOR = base;
}
