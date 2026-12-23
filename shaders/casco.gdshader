shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D esmalte : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D trama : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cuero : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tinte : source_color = vec3(1.);

void fragment() {
	float tipo = round(UV2.x);
	vec4 mapa = texture(esmalte,UV);
	vec3 base = COLOR.rgb;
	float brillo = .3;
	float rugoso = .73;
	float metal = 0.;
	float fuerza = .24;
	if (tipo == 0.) {
		// Fibra pintada. Acumular suciedad bajo la guía y al pie de la copa.
		float borde = smoothstep(.82,1.,UV.y);
		float polvo = max(0.,.93-mapa.a);
		base *= tinte*vec3(.96,.965,.96)*(.93-.105*borde-.51*polvo);
		base = mix(base,vec3(.12,.092,.057),smoothstep(.47,.81,polvo));
		rugoso = mapa.b+.063+.10*borde;
		fuerza = .57;
		brillo = .43;
	} else if (tipo == 2.) {
		metal = .76;
		rugoso = .25+.26*mapa.b;
		brillo = .48;
	} else if (tipo == 3.) {
		mapa = texture(trama,UV*vec2(1.4,4.));
		base *= mapa.a;
		rugoso = mapa.b;
		fuerza = .52;
	} else if (tipo == 4.) {
		mapa = texture(cuero,UV*vec2(5.,2.));
		base *= .55+.34*mapa.a;
		rugoso = .28+.73*mapa.b;
		fuerza = .48;
	} else if (tipo == 5.) {
		rugoso = .53;
	} else {
		base *= .81+.2*mapa.a;
		rugoso = .65+.18*mapa.b;
	}
	ALBEDO = base;
	NORMAL_MAP = vec3(.5+(mapa.rg-.5)*fuerza,1.);
	ROUGHNESS = rugoso;
	METALLIC = metal;
	SPECULAR = brillo;
}
