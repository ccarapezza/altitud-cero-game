shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// El patronaje original conserva los pliegues. UV2 apunta al retazo de
// gabardina (izquierda) o cuero (derecha) del atlas del equipo.
uniform sampler2D tejido : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D pliegues : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D oclusion : filter_linear_mipmap, repeat_disable;

void fragment() {
	vec3 base = texture(tejido,UV2).rgb;
	vec3 normal_map = texture(pliegues,UV).rgb;
	float ao = texture(oclusion,UV).r;
	float leather = step(.5,UV2.x);
	float wear = smoothstep(.034,.107,dot(base,vec3(.3,.6,.1)));
	float crease = clamp(length(normal_map.rg-.5)*2.6,0.,1.);
	ALBEDO = base * COLOR.rgb * mix(1.29,1.48,leather) * mix(.38,1.,ao);
	AO = ao;
	AO_LIGHT_AFFECT = .42;
	ROUGHNESS = mix(.93-.11*wear,.56-.22*wear,leather)+.045*crease;
	SPECULAR = mix(.27,.52,leather);
	NORMAL_MAP = normal_map;
	NORMAL_MAP_DEPTH = mix(1.03,.86,leather);
}
