shader_type canvas_item;
render_mode blend_disabled, unshaded;

// RGBA guarda densidad, luz cenital, transmisión del sol y detalle de borde.
uniform sampler3D field : filter_linear, repeat_enable;
uniform vec3 eye_m;
uniform mat3 axes;
uniform vec2 frustum;
uniform float tile_m;
uniform float thickness_m;
uniform float range_m;
uniform float weather;
varying vec3 direction;

const int STEPS = 28;

void vertex() {
	direction = axes * vec3((UV*2.-1.) * vec2(1.,-1.) * frustum, -1.);
}

vec4 layer(vec3 ray, vec2 pixel) {
	// Intersección del rayo con la capa. También funciona al atravesarla en invertido.
	float dy = abs(ray.y)<.0001 ? (ray.y < 0. ? -.0001 : .0001) : ray.y;
	vec2 edges = (vec2(0.,thickness_m) - eye_m.y) / dy;
	float start = max(0.,min(edges.x,edges.y));
	float end = min(range_m,max(edges.x,edges.y));
	if (end <= start) {
		return vec4(0.);
	}
	vec3 unit = 1. / vec3(tile_m,tile_m,thickness_m);
	vec3 local = eye_m.xzy * unit;
	vec3 direction_uv = ray.xzy * unit;
	// Repartir cada intervalo entre cuatro rayos vecinos. El filtro de
	// bruma los reúne sin cambiar el patrón entre un cuadro y el siguiente.
	vec2 cell = mod(floor(pixel),2.);
	float phase = .5 + (cell.x - .5)*.25 + (abs(cell.x-cell.y) - .5)*.5;
	phase += .12*(fract(52.982 * fract(dot(pixel,vec2(.06711,.005838))))-.5);
	float edge = .408-.14*weather;
	float transmission = 1.;
	vec3 total = vec3(0.);
	// Cerca del horizonte, un metro de trepada desplaza cientos de metros
	// la intersección con la base. Mantener fijas las distancias al ojo y
	// recortar sólo los intervalos que cruzan los bordes. En vertical,
	// aprovechar los 28 intervalos dentro de la capa.
	float steep = smoothstep(.045,.195,abs(dy));
	float first = start*steep;
	float span_m = mix(range_m,end,steep)-first;
	float bend = .76*smoothstep(thickness_m,3500.,span_m);
	float previous = first;
	for (int i=0; i<STEPS; i++) {
		if (previous >= end) { break; }
		float a = max(previous,start);
		float f = float(i+1)/float(STEPS);
		previous = first + span_m*mix(f,f*f,bend);
		float b = min(previous,end);
		if (b <= a) { continue; }
		float distance_m = mix(a,b,phase);
		vec3 sample_pos = local + direction_uv*distance_m;
		vec3 bank = textureLod(field,sample_pos,0.).rgb;
		if (bank.r < edge-.10) { continue; }
		float near = 1.-smoothstep(520.,1950.,distance_m);
		// El detalle fino se disipa al entrar y donde la separación entre
		// muestras es demasiado grande para resolverlo durante el vuelo.
		float envelope = near*smoothstep(20.,195.,distance_m)*(1.-smoothstep(60.,170.,b-a));
		float detail = 0.;
		if (envelope > 0.) {
			detail = (textureLod(field,sample_pos*vec3(2.6,2.6,1.85),0.).a-.54)*envelope;
		}
		float density = smoothstep(edge,.662-.09*weather,bank.r+.20*detail);
		density *= 1.-smoothstep(2100.,range_m,distance_m);
		float opacity = 1. - exp(-density*(b-a)*(.010+.007*near));
		float weight = transmission * opacity;
		// Iluminación y distancia media ponderadas por la contribución visible.
		vec2 light = clamp(bank.gb-.21*detail,vec2(0.),vec2(1.));
		total += weight*vec3(light, sqrt(distance_m/range_m));
		transmission -= weight;
		if (transmission < .015) { break; }
	}
	return vec4(total,1.-transmission);
}

void fragment() {
	COLOR = layer(normalize(direction), FRAGCOORD.xy);
}
