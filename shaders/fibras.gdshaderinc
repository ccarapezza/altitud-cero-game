// La variación longitudinal separa grupos de fibras sin dibujar rayas
// paralelas a lo largo de todo el mechón. Los tamaños se miden en mm.
float fibra_hash(vec2 p) {
	vec3 q = fract(p.xyx*vec3(.1031,.1030,.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

float fibra_ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 t = fract(p);
	t *= t*(3.-2.*t);
	return mix(mix(fibra_hash(i),fibra_hash(i+vec2(1.,0.)),t.x),
		mix(fibra_hash(i+vec2(0.,1.)),fibra_hash(i+1.),t.x),t.y)-.5;
}

// El mismo degradado cruza los mechones cortos y las patillas pintadas.
vec3 color_pelo_corto(float fibra, float peine, float canas) {
	float sien = smoothstep(.071,.114,abs(peine))*(1.-smoothstep(.15,.211,abs(peine)));
	vec3 tinte = vec3(.033,.0194,.0118)+vec3(.105,.102,.092)*canas*sien;
	// Pelo entrecano también en las raíces cortas del frente.
	tinte += vec3(.025,.030,.032)*canas*(1.-sien);
	return tinte*(.77+fibra);
}

float fibras(vec2 mm, float ancho) {
	mm.x += .66*sin(mm.y*.085+mm.x*.22)+.24*cos(mm.y*.23-mm.x*.32);
	float grupo = fibra_ruido(mm*vec2(.16,.043));
	float pelo = fibra_ruido(mm*vec2(1.24,.22));
	float fino = fibra_ruido(mm*vec2(3.04,.52));
	return .24*grupo+.49*pelo*(1.-smoothstep(.56,1.41,ancho))
			+.63*fino*(1.-smoothstep(.19,.58,ancho));
}
