shader_type spatial;
render_mode cull_disabled, depth_draw_never;
instance uniform float phase;
void fragment() {
	vec2 p = UV*2.-1.;
	float r = length(p);
	if (r>1. || r<.13) {discard;}
	// Barrido de cuatro palas. La silueta y el amarillo del extremo coinciden
	// con la hélice en reposo. Suavizar el anillo exterior al alejarse.
	float aa = max(fwidth(r),.009);
	float sweep = cos(4.*(atan(p.y,p.x)+phase+.102*r));
	float blade = smoothstep(-.41,.99,sweep);
	float tip = smoothstep(.93-aa,.93+aa,r);
	float root = smoothstep(.31-aa,.39+aa,r);
	float rim = 1.-smoothstep(1.-1.7*aa,1.,r);
	ALBEDO = mix(mix(vec3(.024,.031,.034),vec3(.49,.51,.465),root),vec3(.84,.476,.053),tip);
	METALLIC = .23;
	ROUGHNESS = .42;
	ALPHA = rim*(.083+.17*blade+.087*tip+.38*(1.-root))*(1.14-.26*r);
}
