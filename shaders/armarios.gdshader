shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D pintura : filter_linear_mipmap, repeat_enable;

varying vec3 p;
void vertex() {
	p = VERTEX;
}

void fragment() {
	vec4 esmalte = texture(pintura,p.xy*vec2(.43,.88)+p.z*.2);
	float base = smoothstep(.01,.68,p.y);
	float canto = 1.-smoothstep(.0,.047,abs(fract((p.x+.343)/.526)-.5));
	float chapa = step(COLOR.r,COLOR.b);
	float polvo = max(.0,.92-esmalte.a);
	vec3 color = mix(COLOR.rgb,vec3(.17,.154,.11),polvo*(.65-.34*base));
	ALBEDO = color*(.63+.37*base)*(1.-.21*chapa*canto);
	ROUGHNESS = mix(.87,.39+esmalte.b*.55,chapa);
	METALLIC = .19*chapa;
}
