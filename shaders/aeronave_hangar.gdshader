shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D pintura : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D metal : filter_linear_mipmap_anisotropic;
uniform sampler2D normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D superficie : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 local;

void vertex(){
	local = VERTEX;
}

void fragment(){
	// La pintura, el normal y el ORM son los de vuelo. En el hangar importa
	// también la distinta rugosidad de la chapa y los depósitos a contraluz.
	vec3 base = texture(pintura,UV).rgb;
	vec3 orm = texture(metal,UV).rgb;
	vec2 p = local.xy*.67+vec2(-.13,.72)*local.z;
	vec4 grano = texture(superficie,p*2.36);
	float grasa = texture(superficie,p*vec2(.37,1.04)).b;
	float vientre = 1.-smoothstep(-.72,-.41,local.y);
	float rack = length((local.xz+vec2(.28,0.))/vec2(1.23,.46));
	float sombra = 1.-vientre*(1.-smoothstep(.55,1.18,rack))*.49;
	ALBEDO = base*(.99+.18*(grano.a-.5)-.083*grasa*vientre)*sombra;
	AO = orm.r*sombra;
	AO_LIGHT_AFFECT = .29;
	METALLIC = orm.b;
	ROUGHNESS = clamp(orm.g+.09*(grano.a-.5)+.15*(grasa-.5),.23,.95);
	SPECULAR = .42;
	NORMAL_MAP = texture(normal,UV).rgb;
	NORMAL_MAP_DEPTH = .91;
}
