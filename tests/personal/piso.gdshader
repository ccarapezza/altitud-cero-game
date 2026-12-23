shader_type spatial;
render_mode specular_disabled;
uniform float rumbo = 0.0;
uniform float avance = 0.0;
varying vec2 punto;
varying float base;
void vertex() {
	base = smoothstep(-5.5,-0.4,VERTEX.z);
	vec2 eje = vec2(sin(rumbo), cos(rumbo));
	punto = vec2(dot(VERTEX.xz, eje),dot(VERTEX.xz, vec2(eje.y,-eje.x)));
}

void fragment() {
	// Las marcas viajan a 1,28 m/s, la velocidad del ciclo en el lugar.
	float distancia = abs(fract((punto.x+avance)/0.32+0.5)-0.5)*0.32;
	float surco = 1.0-smoothstep(0.002,0.002+fwidth(punto.x),distancia);
	float carril = 1.0-smoothstep(0.245,0.27,abs(punto.y));
	float borde = 1.0-smoothstep(0.002,0.002+fwidth(punto.y),abs(abs(punto.y)-0.25));
	float cerca = 1.0-smoothstep(0.48,0.78,abs(punto.x));
	ALBEDO = vec3(0.033,0.049,0.061)+vec3(0.039,0.045,0.044)*(surco*carril+borde)*cerca;
	ALBEDO *= base;
	EMISSION = vec3(0.0097,0.0203,0.0296)*(1.0-base);
	ROUGHNESS = 1.0;
}
