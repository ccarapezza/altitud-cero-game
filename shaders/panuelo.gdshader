shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D trama : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tinte : source_color = vec3(.76,.57,.17);

void fragment() {
	// El hilo sigue el sesgo de cada vuelta. El dobladillo se pierde a distancia.
	vec2 uv = UV2 * vec2(3.8,1.15);
	vec4 hilo = texture(trama, mat2(vec2(.8,.6),vec2(-.6,.8))*uv);
	float filo = abs(UV2.y-.082);
	float borde = 1.-smoothstep(.002,.016+fwidth(filo),filo);
	float visible = 1.-smoothstep(.004,.011,fwidth(UV2.x));
	float pespunte = sin(6.2831853*UV2.x*64.)*visible;
	ALBEDO = tinte*COLOR.rgb*(.91+.12*hilo.a)*(1.+borde*(.23*pespunte-.12)*visible);
	NORMAL_MAP = vec3(.5+.20*(hilo.rg-.5),1.);
	ROUGHNESS = .73+.12*hilo.b;
	SPECULAR = .26;
}
