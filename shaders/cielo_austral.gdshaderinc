// El cielo, la cúpula y el mar comparten direcciones en el espacio del mundo.
uniform sampler2D clouds : source_color, filter_linear, repeat_disable;

vec3 austral_sky(vec3 ray) {
	vec3 horizon = vec3(.354, .387, .411);
	if (ray.y <= 0.) {
		return horizon;
	}

	// En el cenit el acimut es indefinido. Proyectar el paño alto de nubes
	// sobre XZ y terminar la mezcla antes de llegar al borde de la pintura.
	float top = smoothstep(.46, .79, ray.y);
	vec3 ceiling = vec3(0.);
	if (top > 0.) {
		vec2 uv = vec2(.517, .257) + ray.zx * vec2(.217, .284);
		ceiling = mix(textureLod(clouds, uv, 0.).rgb, vec3(.13, .165, .21), .28);
		if (top >= 1.) {
			return ceiling;
		}
	}

	// Conservar la posición del sol en el frente. Detrás, continuar con
	// nubes de la zona gris de la pintura sin reflejar el disco solar.
	float arc = fract(atan(ray.z, ray.x) / TAU + .475) * 2. - 1.;
	float elevation = asin(ray.y);
	float v = .825 - elevation * .88;
	float rear = smoothstep(.35, .5, abs(arc));
	vec3 light = vec3(0.);
	if (rear < 1.) {
		light = textureLod(clouds, vec2(.5 + arc, v), 0.).rgb;
	}
	if (rear > 0.) {
		float u = .71 + .417 * (arc - sign(arc));
		vec2 uv = vec2(u, .692 - elevation * .70 + (u - .71) * .12);
		light = mix(light, textureLod(clouds, uv, 0.).rgb, rear);
	}
	return mix(mix(light, ceiling, top), horizon, smoothstep(.756, .825, v));
}
