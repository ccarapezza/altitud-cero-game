shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D hilo : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec2 uv;
varying float valle;

void vertex() {
	uv = vec2((VERTEX.x+5.4)/8.4,(7.76-VERTEX.y)/4.51);
	valle = VERTEX.z+14.77;
	VERTEX.y -= (.145+.024*cos(uv.x*TAU*9.))*sin(uv.x*PI)*(.38+.62*uv.y);
}

void fragment() {
	vec4 tela = texture(hilo,uv*vec2(10.,5.4));
	vec2 xy = (uv-.5)*vec2(8.4,4.51);
	float d = abs(xy.y);
	float r = length(xy);
	float a = atan(xy.y,xy.x);
	float pixel = max(.0005,fwidth(r));
	vec3 blanco = vec3(.84,.815,.702);
	vec3 celeste = vec3(.159,.397,.619);
	vec3 tinte = mix(blanco,celeste,smoothstep(.748-pixel,.748+pixel,d));
	// Rayos rectos y flamígeros alternados sobre la banda central.
	float t = smoothstep(.20,.575,r);
	float recto = cos(a*16.);
	float onda = -cos(16.*a+1.16*sin(t*5.8));
	float punta = max(recto,onda);
	float marca = mix(-.28,.997,t);
	float rayos = smoothstep(marca-10.*pixel,marca+10.*pixel,punta)*(1.-smoothstep(.574,.59,r));
	float sol = max(rayos,1.-smoothstep(.207-pixel,.207+pixel,r));
	float sombra = smoothstep(.7,1.,punta)*smoothstep(.205,.25,r);
	vec3 oro = mix(vec3(.53,.215,.024),vec3(.99,.603,.093),.43+.57*sombra);
	tinte = mix(tinte,oro,sol);
	float costura = min(min(uv.x,1.-uv.x),min(uv.y,1.-uv.y));
	tinte *= .79+.21*smoothstep(0.,.007,costura);
	ALBEDO = tinte*(.85+valle*1.17)*(.8+.23*tela.a);
	ROUGHNESS = .84;
	SPECULAR = .14;
	BACKLIGHT = tinte*.12;
}
