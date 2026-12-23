shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec3 pigmento = vec3(1.);
uniform float cierre = 0.;

// Coordenadas polares desde la pupila. Todo el casquete gira con la mirada.
void fragment() {
	vec2 p = (UV - .5) / .127;
	float r = length(p);
	float a = atan(p.y, p.x);
	float fibras = sin(a * 47. + sin(a * 19.) * 3. + r * 7.);
	float brillo = .78 + .17 * fibras + .16 * cos(a * 93. - r * 6.);
	vec3 iris = mix(vec3(.146,.058,.018), vec3(.061,.025,.009), r) * brillo;
	iris *= pigmento * (1. - .80 * smoothstep(.72,1.,r));
	iris = mix(vec3(.003,.002,.002),iris,smoothstep(.41,.48,r));
	vec3 blanco = mix(vec3(.355,.309,.274),vec3(.155,.082,.065),smoothstep(1.,2.2,r));
	// El portón se refleja en la córnea. La luz se desplaza sobre el iris
	// al cambiar el ángulo de cámara y se pierde bajo el párpado.
	vec3 rayo = reflect(-VIEW, NORMAL);
	float porton = length((rayo.xy-vec2(-.31,.16))*vec2(6.7,9.));
	float sombra = (1.-.57*smoothstep(.07,.55,NORMAL.y))*(1.-.72*cierre);
	ALBEDO = mix(iris,blanco,smoothstep(.945,1.07,r))*sombra;
	EMISSION = vec3(.59,.54,.44)*(1.-smoothstep(.37,1.,porton))*sombra;
	ROUGHNESS = .24;
	SPECULAR = .43;
}
