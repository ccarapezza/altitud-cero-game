shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled, world_vertex_coords;

uniform sampler2D foam : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform float seconds;
uniform float meters = 4.;
varying float opacity;
varying float drop;
varying vec2 flow;

float random(float x) {
	return fract(sin(x) * 11781.386);
}

void vertex() {
	float t = seconds - INSTANCE_CUSTOM.x;
	float power = INSTANCE_CUSTOM.y;
	float slot = UV2.x;
	float seed = 83.*INSTANCE_CUSTOM.z + slot*3.273;
	float a = random(seed);
	float b = random(seed+4.1);
	float c = random(seed+8.6);
	vec3 forward = MODEL_MATRIX[0].xyz;
	vec3 side = MODEL_MATRIX[2].xyz * INSTANCE_CUSTOM.w;
	vec3 base = MODEL_MATRIX[3].xyz;
	vec3 up = vec3(0.,1.,0.);
	vec2 corner = UV - .5;
	float dt = max(t,0.);
	// El agua inicialmente acelera hacia fuera. El aire frena las gotas finas.
	float impulse = (1.-exp(-dt*6.6)) * power;
	float spread = impulse * (7.6+8.1*a);
	float height = impulse * (3.2+5.1*b) - 4.9*dt*dt;
	vec3 drift = vec3(5.2,0.,-3.2)*dt - forward * (.4+c)*impulse;
	vec3 origin = side*spread + up*height + drift;
	vec3 offset;
	float life = .52 + .38*c;
	drop = step(2.5,slot);
	opacity = power * smoothstep(.0,.018,dt) * (.72+.52*a);
	flow = vec2(a+.16*dt,b+.31*dt);
	if (drop < .5) {
		// Espuma en la base, cortina de agua y niebla que se desgarra arriba.
		float scale = .82 + .64*power;
		vec2 size = vec2(2.65+dt*5.,1.6+dt*4.2) * scale;
		if (slot < .5) {
			origin = side*(.53*spread) + up*(.14+.27*height) + drift;
			size *= vec2(1.35,.7);
			opacity *= .42;
		} else if (slot < 1.5) {
			origin -= up*.26;
			opacity *= .52;
		} else {
			origin += up*(.38+.46*c)*power;
			size *= vec2(1.25,1.4);
			opacity *= .20;
		}
		vec2 q = corner * size;
		offset = INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y;
	} else {
		// Trazas breves alineadas con la salida lateral y la caída balística.
		life = .19 + .26*c;
		origin += side*(a-.5)*1.1 + up*(b-.5)*power;
		vec3 velocity = (side*(7.6+8.1*a)+up*(3.2+5.1*b)) * power*exp(-dt*6.6)*6.6 - up*9.8*dt;
		vec3 across = cross(velocity, CAMERA_POSITION_WORLD-base);
		across /= max(.001,length(across));
		offset = velocity*corner.y*.009 + across*corner.x*(.012+.068*c);
	}
	opacity *= 1.-smoothstep(life*.09,life,dt);
	opacity *= smoothstep(.75,3.3,length(CAMERA_POSITION_WORLD-base)*meters);
	VERTEX = base + (origin + (opacity > .001 ? offset : vec3(0.))) / meters;
}

void fragment() {
	vec2 edge = UV*2.-1.;
	float profile = max(0.,1.-dot(edge,edge));
	vec4 bubbles = texture(foam,flow+UV*.43);
	float density = smoothstep(.28,.88,bubbles.b*.56+bubbles.a*.44+.22*profile);
	float froth = profile * (.09 + density*1.05);
	ALBEDO = mix(vec3(.58,.74,.81),vec3(.98,.98,.925),clamp(.35+UV.y*.34+bubbles.a*.24,0.,1.));
	// Disolver cada penacho al cruzar la cresta que tiene debajo.
	float z = textureLod(depth_map,SCREEN_UV,0.).r;
	vec4 bed = INV_PROJECTION_MATRIX * vec4(SCREEN_UV*2.-1.,z,1.);
	float depth = (VERTEX.z - bed.z / max(bed.w,.00001)) * meters;
	ALPHA = opacity * mix(froth,profile,drop) * smoothstep(.0,.72,depth);
}
