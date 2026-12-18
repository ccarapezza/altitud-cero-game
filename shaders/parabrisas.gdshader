shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;

// Microgotas en el vidrio. El flujo las arrastra hacia arriba y hacia los parantes.
uniform float seconds;
uniform float wetness;
varying float opacity;

void vertex() {
	vec4 seed = INSTANCE_CUSTOM;
	float cycle = seconds*(1.12+seed.z*1.7)+seed.w;
	float age = fract(cycle);
	vec2 origin = fract(seed.xy + floor(cycle)*vec2(.761,.517))*2.-1.;
	float side = sign(origin.x);
	float size = .0016 + .0104*pow(seed.w,4.);
	vec2 center = vec2(side*(.16+.71*abs(origin.x)),origin.y*.49-.105);
	vec2 course = normalize(vec2(center.x, .43+.23*seed.z));
	center += course * (age*age*age * (.155 + seed.z*.32));
	vec2 q = (UV*2.-1.) * size;
	q.y *= 1.13 + 5.5*age*age*age;
	vec2 offset = mat2(vec2(course.y,-course.x),course)*q;
	offset.x *= VIEWPORT_SIZE.y/VIEWPORT_SIZE.x;
	POSITION = vec4(center + offset, 1., 1.);
	opacity = smoothstep(.13,.43,abs(center.x))*smoothstep(.0,.06,age)*(1.-smoothstep(.4,1.,age));
	opacity *= wetness * (.37 + .48*seed.z);
}

void fragment() {
	vec2 q = UV*2.-1.;
	float r = length(q);
	float border = smoothstep(.48,.86,r);
	float light = smoothstep(.32,.91,q.y-q.x*.36);
	float highlight = exp(-16.*dot(q-vec2(.22,-.52),q-vec2(.22,-.52)));
	ALBEDO = mix(vec3(.019,.054,.083),vec3(.91,.98,1.),light+highlight);
	ALPHA = opacity * (.14+.6*border+.24*light+.65*highlight) * (1.-smoothstep(.72,1.,r));
}
