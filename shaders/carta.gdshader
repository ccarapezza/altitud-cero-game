shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D carta : source_color, filter_linear, repeat_disable;
uniform sampler2D papel : filter_linear_mipmap_anisotropic, repeat_enable;

void vertex(){
	vec2 edge = abs(UV-.5)*2.;
	VERTEX.y += .004*smoothstep(.965,1.,edge.y)*pow(edge.x,4.)
			+.005*smoothstep(.969,1.,edge.x)*pow(edge.y,2.);
}

void fragment(){
	vec2 dx = dFdx(UV)*.28;
	vec2 dy = dFdy(UV)*.28;
	vec3 rgb = .25*(texture(carta,UV+dx+dy).rgb+texture(carta,UV-dx-dy).rgb
			+texture(carta,UV+dx-dy).rgb+texture(carta,UV-dx+dy).rgb);
	vec2 metros = UV*vec2(2.45,1.43);
	vec4 poros = texture(papel,metros*2.1);
	vec4 mancha = texture(papel,metros*.81);
	vec2 p = fract(UV*vec2(4.,2.)+.5)-.5;
	vec2 doblez = 1.-smoothstep(vec2(0.),vec2(.027),abs(p));
	vec2 f = doblez*sign(p);
	float edge = min(min(UV.x,1.-UV.x),min(UV.y,1.-UV.y));
	float uso = (1.-smoothstep(.0,.023,edge))*(.14+.28*mancha.b);
	float tinta = .93+(.29*poros.a+.18*mancha.a-.235);
	vec3 papel_viejo = vec3(1.,.971,.896)-uso*vec3(.29,.54,.9);
	ALBEDO = (rgb*tinta*papel_viejo+.038*max(doblez.x,doblez.y))*.49;
	NORMAL_MAP = vec3(.5+(poros.rg-.5)*.34+f*.115,1.);
	ROUGHNESS = .84;
	SPECULAR = .14;
}
