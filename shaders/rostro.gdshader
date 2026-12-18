shader_type spatial;
render_mode cull_disabled;
uniform sampler2D rostro : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
instance uniform float voz = 0.;
varying float boca;

void vertex() {
	// El mentón acompaña al labio inferior. Las comisuras y las orejas se mantienen.
	float front = smoothstep(0.055,0.085,VERTEX.z);
	float half_width = 1.0 - smoothstep(0.013,0.030,abs(VERTEX.x));
	float jaw = (1.0-smoothstep(-0.024,-0.016, VERTEX.y)) * front;
	boca = (1.0 - smoothstep(0.0005,0.0044,abs(VERTEX.y+.018))) * front * half_width;
	VERTEX.y -= voz * jaw * (.0034+.0038*half_width);
	VERTEX.z -= voz * jaw * .0019;
}
void fragment() {
	vec3 piel = texture(rostro,UV).rgb;
	ALBEDO = mix(piel,vec3(.022,.007,.005),voz*smoothstep(.32,.86,boca));
	ROUGHNESS = .81;
	SPECULAR = .26;
}
