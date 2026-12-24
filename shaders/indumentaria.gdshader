shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// El patronaje original conserva los pliegues. UV2 apunta al retazo de
// gabardina (izquierda) o cuero (derecha) del atlas del equipo.
uniform sampler2D tejido : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D pliegues : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D oclusion : filter_linear_mipmap, repeat_disable;

uniform vec3 tono = vec3(1.);
uniform float desgaste = .32;
uniform bool impermeable = false;
uniform bool servicio = false;
uniform bool con_sarga = false;
uniform sampler2D trama : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cuero : filter_linear_mipmap_anisotropic, repeat_enable;

void fragment() {
	vec3 base = texture(tejido,UV2,con_sarga ? .84 : 0.).rgb;
	vec3 normal_map = texture(pliegues,UV).rgb;
	float ao = texture(oclusion,UV).r;
	float leather = step(.5,UV2.x);
	float wear = smoothstep(.034,.107,dot(base,vec3(.3,.6,.1)));
	float crease = clamp(length(normal_map.rg-.5)*2.6,0.,1.);
	ALBEDO = base * COLOR.rgb * mix(1.29,1.48,leather) * mix(.38,1.,ao);
	AO = ao;
	AO_LIGHT_AFFECT = .42;
	ROUGHNESS = .93-.11*wear+.045*crease;
	SPECULAR = .27;
	if (servicio) {
		// Sarga tupida. Un paño de bajo contraste queda visible cuando los
		// hilos ya se funden en el plano general. Ambas escalas usan el molde.
		vec4 sarga = texture(trama,UV*25.);
		vec4 urdimbre = texture(trama,UV*5.7);
		float trama_luz = dot(base,vec3(.3,.59,.11));
		ALBEDO = COLOR.rgb * mix(.32,1.,ao) * (.52+.44*sarga.a+.13*urdimbre.a+.58*trama_luz);
		float tinte_local = dot(urdimbre.rg-.5,vec2(.38,.26));
		ALBEDO *= vec3(.95,.985,1.035)*(1.-.10*crease+tinte_local);
		ROUGHNESS = clamp(.51+.38*sarga.b+.08*crease-.15*tinte_local,.65,.94);
		SPECULAR = .23;
		RIM = .15;
		RIM_TINT = .91;
		normal_map.rg = .5+1.36*(normal_map.rg-.5)+.37*(sarga.rg-.5)+.066*(urdimbre.rg-.5);
	} else if (leather > .5) {
		// Grano fino sobre el molde, satinado en las crestas del pliegue.
		vec4 piel = texture(cuero,UV*17.);
		normal_map.rg += (piel.rg-.5)*.29;
		ROUGHNESS = clamp(piel.b+.045-.11*wear+.065*crease,.4,.76);
		SPECULAR = .41;
		AO *= piel.a;
		ALBEDO *= (.74+.29*piel.a)*mix(vec3(.86,.89,.96),vec3(1.12,1.03,.92),wear);
	} else if (con_sarga) {
		// La fibra usa las UV del patrón y su base tangente. El color
		// sigue en la segunda isla, sin repetir los bordes del recorte.
		vec4 hilo = texture(trama,UV*24.);
		normal_map.rg += (hilo.rg-.5)*.27;
		ROUGHNESS = clamp(hilo.b+.06-.13*wear+.06*crease,.56,.96);
		AO *= .6+.4*hilo.a;
		ALBEDO *= (.93+.13*hilo.a)*mix(vec3(.89,.91,.94),vec3(1.06,1.06,1.),wear);
	}
	float rozado = wear * desgaste;
	ALBEDO *= mix(tono, vec3(1.), .19*rozado);
	ALBEDO *= 1.+.19*rozado-.08*desgaste*(1.-ao);
	if (impermeable) {
		ROUGHNESS = mix(.49, .71, rozado);
		SPECULAR = .48;
		normal_map.rg = mix(vec2(.5), normal_map.rg, .72);
	}
	NORMAL_MAP = normal_map;
	NORMAL_MAP_DEPTH = mix(1.03,.86,leather);
}
