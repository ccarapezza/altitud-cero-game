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
	float dy = abs(ray.y)<.0001 ? .0001 : ray.y;
	vec2 edges = (vec2(0.,thickness_m) - eye_m.y) / dy;
	float start = max(0.,min(edges.x,edges.y));
	float end = min(range_m,max(edges.x,edges.y));
	if (end <= start) {
		return vec4(0.);
	}
	float length_m = end - start;
	vec3 unit = 1. / vec3(tile_m,tile_m,thickness_m);
	vec3 local = (eye_m + ray * start).xzy * unit;
	vec3 span = ray.xzy * unit * length_m;
	// Concentrar muestras cerca del piloto en los recorridos largos.
	float bend = .60*smoothstep(460.,2600.,length_m);
	// Repartir cada intervalo entre cuatro rayos vecinos. El filtro de
	// bruma los reúne sin cambiar el patrón entre un cuadro y el siguiente.
	vec2 cell = mod(floor(pixel),2.);
	float jitter = (cell.x - .5)*.25 + (abs(cell.x-cell.y) - .5)*.5;
	jitter += .22*(fract(52.982 * fract(dot(pixel,vec2(.06711,.005838))))-.5);
	float edge = .455-.14*weather;
	float transmission = 1.;
	vec3 total = vec3(0.);
	for (int i=0; i<STEPS; i++) {
		float f = (float(i)+.5) / float(STEPS);
		float step_size = (1.+bend*(2.*f-1.))/float(STEPS);
		float along = mix(f,f*f,bend) + jitter*step_size;
		float distance_m = start + length_m*along;
		vec3 sample_pos = local + span*along;
		vec3 bank = textureLod(field,sample_pos,0.).rgb;
		if (bank.r < edge-.165) { continue; }
		float near = 1.-smoothstep(520.,1950.,distance_m);
		float fine = 0.;
		if (near > 0.) {
			fine = textureLod(field,sample_pos*vec3(4.3,4.3,2.7),0.).a-.54;
		}
		float density = smoothstep(edge-.065*(1.-near),.68-.09*weather-.07*near,bank.r+near*fine*.32);
		density *= 1.-smoothstep(2100.,range_m,distance_m);
		float opacity = 1. - exp(-density*length_m*step_size*(.010+.007*near));
		float weight = transmission * opacity;
		// Iluminación y distancia media ponderadas por la contribución visible.
		vec2 light = clamp(bank.gb - fine*near*.34, vec2(0.),vec2(1.));
		total += weight*vec3(light, sqrt(distance_m/range_m));
		transmission -= weight;
		if (transmission < .015) { break; }
	}
	return vec4(total,1.-transmission);
}

void fragment() {
	COLOR = layer(normalize(direction), FRAGCOORD.xy);
}
