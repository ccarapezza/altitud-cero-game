shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D madera : filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 local;
varying vec3 cara;

void vertex() {
	local = VERTEX - vec3(6.4,1.06,6.30);
	cara = NORMAL;
}

float apoyo(vec2 p, vec2 medio, float radio) {
	return 1.-smoothstep(.0,radio,length(max(abs(p)-medio,vec2(0.))));
}

void fragment() {
	// Las vetas recorren el eje largo, incluso en los dos cantos.
	vec2 p = local.xz;
	vec2 distancia = vec2(1.82,1.09)-abs(p);
	float filo = min(distancia.x,distancia.y);
	float canto = 1.-abs(cara.y);
	vec2 uv = p / vec2(3.64,2.18)+.5;
	uv -= sign(p)*abs(cara.xz)*(-local.y+.011)*vec2(.27,.46);
	vec4 muestra = texture(madera,uv);
	float roce = 1.-smoothstep(.0,.016+(muestra.a-.49)*.033,filo);
	roce *= 1.-smoothstep(.006,.037,-local.y);
	float valor = muestra.a+.067*roce-.045*canto;
	vec3 base = mix(vec3(.068,.026,.011),vec3(.305,.156,.072),smoothstep(.19,.84,valor));
	base = mix(base,vec3(.32,.198,.099),.29*roce);
	// Dos marcas de taza incompletas y sombra corta al pie de objetos fijos.
	vec2 jarro = p-vec2(1.548,-.591);
	float aro = abs(length(jarro+vec2(.072,-.102))-.047);
	float ancho = max(fwidth(aro),.0002);
	float mancha = (1.-smoothstep(.0,.0028+ancho,aro))*(1.-smoothstep(.46,.59,muestra.a));
	float sombra = .48*apoyo(jarro,vec2(.0),.103)+.49*apoyo(p+vec2(1.4,.67),vec2(.06),.111);
	sombra += .36*apoyo(p+vec2(1.54,-.09),vec2(.171,.236),.048);
	sombra += .26*apoyo(p-vec2(1.47,-.04),vec2(.019,.22),.014);
	base *= 1.-.26*mancha-sombra;
	ALBEDO = base;
	ROUGHNESS = clamp(muestra.b+.06*mancha-.12*roce,.31,.88);
	SPECULAR = .31;
	// El tablero se proyecta en el espacio de la mesa y conserva el relieve si se gira.
	vec3 veta = vec3(muestra.r-.5,0.,.5-muestra.g);
	NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*MODEL_NORMAL_MATRIX*veta*1.38);
}
