shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform float metal;
uniform float rugosidad;
uniform sampler2D superficie : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 local;

void vertex(){
	local = VERTEX;
}

void fragment(){
	// Esmaltes sin atlas, incluidos los tanques. Conservar el color de
	// vértice y los parámetros del acabado que llegan en el GLB.
	vec2 uv = vec2(local.x+.37*local.z,local.y+.48*local.z);
	vec4 fino = texture(superficie,uv*1.2);
	float placa = texture(superficie,.46*uv+local.xz*.11).a;
	float moteado = .31*(fino.a-.5)+.29*(placa-.5);
	ALBEDO = COLOR.rgb*(.96+moteado);
	METALLIC = metal;
	ROUGHNESS = clamp(rugosidad+moteado*.42,.24,.95);
	SPECULAR = .36;
}
