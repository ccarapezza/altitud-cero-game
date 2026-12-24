shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
uniform vec3 pie[4];
varying vec2 piso;

void vertex(){
	piso = VERTEX.xz;
}

float apoyo(vec3 atras, vec3 punta) {
	vec2 eje = punta.xz-atras.xz;
	float u = clamp(dot(piso-atras.xz,eje)/max(.00001,dot(eje,eje)),-.2,1.31);
	float d = length(piso-atras.xz-u*eje);
	float h = max(0.,mix(atras.y,punta.y,u));
	float sombra = .72*(1.-smoothstep(.027,.105,d))*(1.-smoothstep(.002,.086,h));
	sombra += .36*(1.-smoothstep(.03,.29+h,d))*(1.-smoothstep(.0,.26,h));
	return sombra;
}

void fragment(){
	float sombra = max(apoyo(pie[0],pie[1]),apoyo(pie[2],pie[3]));
	float masa = 1.-smoothstep(.15,.69,length(piso));
	ALBEDO = vec3(.003,.005,.007);
	ALPHA = min(.84,sombra+.36*masa);
}
