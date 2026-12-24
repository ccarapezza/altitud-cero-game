shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec3 pigmento = vec3(1.);
uniform float cierre = 0.;

// Coordenadas polares desde la pupila. Todo el casquete gira con la mirada.
void fragment() {
	vec2 p = (UV - .5) / .12;
	float r = length(p);
	float a = atan(p.y, p.x);
	float fibras = sin(a * 47. + sin(a * 19.) * 3. + r * 7.);
	float detalle = 1.-smoothstep(.035,.16,fwidth(r));
	float brillo = .76 + detalle*(.23 * fibras + .16 * cos(a * 93. - r * 6.));
	vec3 iris = mix(vec3(.146,.058,.018), vec3(.061,.025,.009), r) * brillo;
	iris *= pigmento * (1. - .80 * smoothstep(.72,1.,r));
	iris = mix(vec3(.003,.002,.002),iris,smoothstep(.38,.445,r));
	vec3 blanco = mix(vec3(.42,.406,.377),vec3(.166,.121,.095),smoothstep(.94,2.1,r));
	// El portón se refleja en la córnea. La luz se desplaza sobre el iris
	// al cambiar el ángulo de cámara y se pierde bajo el párpado.
	vec3 rayo = reflect(-VIEW, NORMAL);
	float porton = length((rayo.xy-vec2(-.31,.16))*vec2(6.9,10.2));
	float sombra = (1.-.67*smoothstep(-.04,.41,NORMAL.y))*(1.-.79*cierre);
	float limbo = max(.072,.55*fwidth(r));
	ALBEDO = mix(iris,blanco,smoothstep(1.-limbo,1.+limbo,r))*sombra;
	EMISSION = vec3(.48,.54,.64)*(1.-smoothstep(.21,1.+.4*fwidth(porton),porton))*sombra;
	ROUGHNESS = .24;
	SPECULAR = .255*sombra;
}
