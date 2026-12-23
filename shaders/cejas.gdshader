shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
uniform vec3 tono_pelo = vec3(1.);
uniform sampler2D pelo : source_color, filter_linear_mipmap_anisotropic;

void fragment() {
	vec4 texel = texture(pelo, UV, -.45);
	ALBEDO = tono_pelo * (vec3(.023,.014,.010) + .48 * texel.rgb);
	ALPHA = pow(texel.a,.68) * .975;
	ROUGHNESS = .8;
	SPECULAR = .16;
}
