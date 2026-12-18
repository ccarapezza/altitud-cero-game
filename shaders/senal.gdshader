shader_type canvas_item;
render_mode unshaded;

// La fuente es una hoja de 2 × 2. El reloj es local a la toma para respetar la pausa.
uniform vec2 cell = vec2(0.0);
uniform float frame = 0.0;
uniform float motion = 1.0;

float noise(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(.1031,.1030,.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	vec2 p = UV;
	float line = floor(p.y * 136.0);
	float scan = fract(p.y - .082 * frame / 24.0 + .14);
	float band = 1.0 - smoothstep(.0,.035,abs(scan - .51));
	float grain = noise(floor(p * vec2(175.0,165.0)) + frame * 13.7) - .5;
	float jitter = noise(vec2(line,frame)) - .5;
	p.x += jitter * (.00065 + .0045 * band) * motion;
	// Separación ligera de la crominancia. Los márgenes evitan que se filtre otra pose.
	vec2 q = (cell + clamp(p,vec2(.012),vec2(.988))) * .5;
	vec2 bleed = vec2(.0025 + .0012 * band,0.0);
	vec3 color = texture(TEXTURE,q).rgb;
	color.r = mix(color.r,texture(TEXTURE,q+bleed).r,.61);
	color.b = mix(color.b,texture(TEXTURE,q-bleed).b,.63);
	float luma = dot(color, vec3(.299,.587,.114));
	color = mix(color,vec3(luma),.08);
	float lines = cos(p.y*6.283185*62.0);
	float edge = smoothstep(.24,.75,length(p-.5));
	color *= (1.0 - .18*edge) * (.975 + .065*lines);
	color += vec3(.012,.019,.017) + .053*grain + band*(.025+.048*jitter)*motion;
	COLOR = vec4(color,COLOR.a);
}
