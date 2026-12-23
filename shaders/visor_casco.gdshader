shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D roces : filter_linear_mipmap_anisotropic, repeat_disable;

void fragment() {
	// Policarbonato ahumado. Los reflejos del portón y los ventanales quedan
	// fijos en el hangar al girar la pantalla sobre su propio eje.
	vec3 r = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	float lateral = r.z/max(.01,r.x);
	float puerta = smoothstep(.6,.67,r.x)*(1.-smoothstep(.74,.89,abs(lateral)));
	puerta *= smoothstep(-.13,-.06,r.y)*(1.-smoothstep(.54,.62,r.y));
	float franja = smoothstep(.22,.27,r.y)*(1.-smoothstep(.39,.43,r.y));
	float ventana = smoothstep(.54,.72,abs(r.z))*franja;
	ventana *= smoothstep(.08,.21,abs(fract(r.x*6.)-.5));
	float rasante = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	vec4 surco = texture(roces,UV*vec2(.56,.64)+vec2(.21,.13));
	float filo = smoothstep(.86,1.,UV.y);
	ALBEDO = COLOR.rgb*(.51+.28*UV.y);
	EMISSION = vec3(.32,.399,.46)*(.115+.27*rasante)*(puerta+.62*ventana);
	ROUGHNESS = .091+.18*surco.b+.07*filo;
	SPECULAR = .55;
	METALLIC = .17;
}
