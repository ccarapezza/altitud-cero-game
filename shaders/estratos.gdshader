shader_type canvas_item;
render_mode blend_disabled, unshaded;

// RGBA guarda densidad, luz cenital, transmisión del sol y densidad filtrada.
uniform sampler3D field : filter_linear, repeat_enable;
uniform vec3 eye_m;
uniform mat3 axes;
uniform vec2 frustum;
uniform float tile_m;
uniform float thickness_m;
uniform float range_m;
uniform float upper;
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
	float edge = .37-.14*weather-.185*upper;
	float transmission = 1.;
	vec3 total = vec3(0.);
	// Cerca del horizonte, un metro de trepada desplaza cientos de metros
	// la intersección con la base. Mantener fijas las distancias al ojo y
	// recortar sólo los intervalos que cruzan los bordes. En vertical,
	// aprovechar los 28 intervalos dentro de la capa.
	float steep = mix(smoothstep(.045,.195,abs(dy)),1.,upper);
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
		vec4 bank = textureLod(field,sample_pos,0.);
		// Una sola lectura. Filtrar la densidad ANTES de calcular la
		// opacidad evita que un filamento aparezca y desaparezca entre rayos.
		float footprint = smoothstep(18.,145.,b-a);
		float shape = mix(bank.r,bank.a,.24+.76*footprint);
		if (shape < edge) { continue; }
		float near = 1.-smoothstep(520.,1950.,distance_m);
		float density = smoothstep(edge,.72-.09*weather-.19*upper,shape);
		density *= 1.-smoothstep(mix(2100.,12500.,upper),range_m,distance_m);
		float opacity = 1. - exp(-density*(b-a)*(.010+.007*near));
		float weight = transmission * opacity;
		// Iluminación y distancia media ponderadas por la contribución visible.
		total += weight*vec3(bank.gb, sqrt(distance_m/range_m));
		transmission -= weight;
		if (transmission < .015) { break; }
	}
	return vec4(total,1.-transmission);
}

void fragment() {
	COLOR = layer(normalize(direction), FRAGCOORD.xy);
}
