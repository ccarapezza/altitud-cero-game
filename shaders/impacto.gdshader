shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled, world_vertex_coords;

uniform sampler2D foam : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform float seconds;
uniform float power;
uniform float dive;
varying float alpha;
varying float drop;
varying float light;
varying vec2 noise_uv;

void vertex() {
	vec3 seed = INSTANCE_CUSTOM.xyz;
	float slot = INSTANCE_CUSTOM.w;
	// Cada surtidor sigue un rumbo común. Parte del agua queda rezagada
	// entre la base y la punta, con gotas libres en la periferia.
	float spoke = floor(seed.x*31.);
	float angle = spoke*2.39996 + (seed.z-.5)*.22;
	vec2 dir = vec2(cos(angle),sin(angle));
	float jet = .5+.5*sin(spoke*4.91);
	float start = .14*seed.y*seed.y;
	float t = max(0.,seconds-start);
	float front = 1.-.78*dive;
	float radial = (12.+19.*jet)*power;
	float height = (12.+26.*(1.-jet)+9.*dive)*power;
	float drag = 1.28;
	vec2 size;
	drop = step(.36,slot);
	alpha = 1.;
	if (slot < .12) {
		// Zócalo de espuma densa que levanta la superficie.
		height *= .08+.31*seed.z;
		size = vec2(4.6,3.4) + vec2(6.,4.)*t;
		alpha = .87*(1.-smoothstep(.55,2.35,t));
	} else if (drop < .5) {
		// Láminas ascendentes que se abren y se vuelven neblina.
		height *= .28+.74*seed.z;
		radial *= .45+.56*seed.z;
		drag = .88;
		size = vec2(.91+.85*seed.y,5.1+3.4*seed.z)+vec2(2.35,2.1)*t;
		alpha = .72*(1.-smoothstep(.34,1.96,t));
	} else {
		drag = .94;
		height *= .45+.76*seed.z;
		radial *= .55+.82*seed.y;
		size = vec2(.024+.098*seed.z,.54+1.6*seed.y);
		alpha = 1.-smoothstep(.45,2.3,t);
	}
	vec3 speed = vec3(dir.x*radial+front*(16.+seed.y*8.),height,dir.y*radial);
	float impulse = (1.-exp(-drag*t))/drag;
	vec3 base = vec3(front*(start*68.-.8),-.45,dir.y*(.5+1.6*seed.y));
	vec3 origin = base + speed*impulse - vec3(0.,4.905*t*t,0.);
	vec3 slope = speed*exp(-drag*t) - vec3(0.,9.81*t,0.);
	float unit = length(MODEL_MATRIX[0].xyz);
	vec3 center = (MODEL_MATRIX * vec4(origin,1.)).xyz;
	vec3 along = normalize(mat3(MODEL_MATRIX)*slope);
	vec3 eye = normalize(CAMERA_POSITION_WORLD-center);
	vec3 across = cross(along,eye);
	across /= max(length(across),.001);
	if (slot < .12) {
		across = INV_VIEW_MATRIX[0].xyz;
		along = INV_VIEW_MATRIX[1].xyz;
	}
	alpha *= smoothstep(.0,.048,t);
	light = clamp(.26+.16*seed.z+.033*origin.y+.22*dir.x,.0,1.);
	noise_uv = seed.xy + t*vec2(.09,.22);
	vec2 xy = (UV-.5)*size*smoothstep(.0,.18,t+.046);
	VERTEX = center + (alpha > .001 ? (across*xy.x+along*xy.y)*unit : vec3(0.));
}

void fragment() {
	vec2 edge = UV*2.-1.;
	float profile = max(0.,1.-dot(edge,edge));
	vec4 spray = texture(foam,noise_uv+UV*vec2(.33,.53));
	float wind = .65*spray.b+.35*spray.a;
	float density = smoothstep(.23,.87,wind+profile*.23);
	float froth = profile*(.21+1.24*density);
	ALBEDO = mix(vec3(.225,.34,.412),vec3(.995,.965,.89),clamp(light+.3*(wind-.5),0.,1.));
	float z = textureLod(depth_map,SCREEN_UV,0.).r;
	vec4 bed = INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,z,1.);
	float depth = VERTEX.z - bed.z/max(.00001,bed.w);
	ALPHA = clamp(alpha*mix(froth,profile,drop),0.,1.)*smoothstep(.0,.17,depth);
}
