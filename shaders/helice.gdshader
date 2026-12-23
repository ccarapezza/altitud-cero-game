shader_type spatial;
render_mode cull_disabled, depth_draw_never;
instance uniform float phase;
void fragment() {
	vec2 p = UV*2.-1.;
	float r = length(p);
	if (r>1. || r<.13) {discard;}
	// Cuatro palas y barrido continuo en vez de discos que parpadean a 30 Hz.
	float sweep = cos(4.*(atan(p.y,p.x)+phase+.12*r));
	float blade = smoothstep(.02,.95,sweep);
	float tip = smoothstep(.89,.906,r)*(1.-smoothstep(.97,1.,r));
	ALBEDO = mix(vec3(.031,.037,.043),vec3(.78,.63,.31),tip);
	ROUGHNESS = .43;
	ALPHA = (.093+.25*blade+.1*tip)*(1.-smoothstep(.97,1.,r));
}
