shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D surface : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec2 p;
void vertex(){
	p = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}

float franja(float d, float punta, float ancho) {
	return 1.-smoothstep(punta-ancho,punta+ancho,abs(d));
}

float contacto(vec2 q) {
	float main_wheel = length((vec2(q.x,abs(q.y))-vec2(-.74,1.18))*vec2(1.,1.62));
	float nose = length((q-vec2(3.46,0.))*vec2(1.,1.12));
	float d = min(main_wheel,nose);
	float lateral = length((q-vec2(-.37,0.))/vec2(5.3,1.69));
	float ala = length((q+vec2(.87,0.))/vec2(1.46,4.6));
	return (.31+.69*smoothstep(.12,1.27,min(lateral,ala)))*
			(.09+.91*smoothstep(.095,.52,d));
}

float utileria(vec2 offset) {
	float d = length(max(vec2(0.),abs(offset)-vec2(.62,.31)));
	return .32+.68*smoothstep(.0,.71,d);
}

void fragment() {
	vec4 grain = texture(surface,p*.65);
	vec4 dust = texture(surface,p*.157+vec2(.2,.53));
	vec4 wear = texture(surface,mat2(vec2(.035,.013),vec2(-.013,.035))*p+.438);
	vec2 px = fwidth(p);
	float pixel = max(max(px.x,px.y),.0006);
	float interior = 1.-smoothstep(10.,16.,p.x);
	// Cortes de dilatación, árido en el borde y masilla en el fondo.
	vec2 cell = (p-1.5)/4.5;
	vec2 joint = abs(fract(cell+.5)-.5)*4.5;
	float seam = min(joint.x,joint.y)+.008*(grain.a-.5);
	float cut = franja(seam,.009,pixel)*(.018/(.018+pixel));
	float edge = franja(seam,.035+.04*(grain.a-.5),pixel+.021);
	float slab = fract(dot(floor(cell),vec2(.4366,.154)));
	float light = .75+.54*(dust.a-.5)+.26*(grain.a-.5)+.45*(wear.a-.5)+.13*slab;
	vec3 tint = mix(vec3(.112,.129,.133),vec3(.088,.109,.117),interior);
	vec3 base = tint*light*(1.-.62*cut+.09*edge);
	// Caucho de los trenes al entrar al taller. Dos huellas de rueda y el giro
	// de la barra de remolque se funden en el sentido de rodaje.
	float lane = min(abs(p.y),abs(p.y+9.));
	float track = abs(lane-1.18+.041*(wear.b-.5));
	float wheel = franja(track,.10,.08+pixel);
	float arc = abs(length(p-vec2(12.3,5.41))-6.61);
	float skid = franja(arc,.125,.065+pixel)*smoothstep(6.,9.,p.x);
	float trails = max(wheel,skid)*smoothstep(-2.,1.,p.x)*smoothstep(.21,.78,dust.b+.23*(grain.a-.5));
	base *= 1.-.34*trails;
	float oil = smoothstep(.49,.72,wear.b+.23*dust.b+.085*grain.a);
	base *= 1.-.26*oil;
	// Señalética gastada. La pintura del pasillo está interrumpida por las juntas.
	float zone = abs(abs(p.y+4.5)-9.);
	float boundary = min(min(lane,abs(p.y+4.5)),zone);
	float paint = franja(boundary,.052,pixel);
	paint = max(paint,franja(p.x-5.88,.067,pixel)*step(abs(p.y+4.5),9.));
	paint = max(paint,franja(p.x-5.63,.019,pixel)*step(abs(p.y+4.5),9.));
	paint *= smoothstep(.23,.53,.52*dust.a+.35*grain.a+.13*wear.b-.38*cut);
	base = mix(base,vec3(.67,.338,.046)*light,paint);
	float contact = contacto(p)*contacto(p+vec2(4.,9.));
	vec2 mesa = abs(p-vec2(6.4,6.3));
	float patas = length(mesa-vec2(1.6,.8));
	contact *= .23+.77*smoothstep(.027,.24,patas);
	contact *= .55+.45*smoothstep(.24,1.51,length(max(vec2(0.),mesa-vec2(1.45,.7))));
	contact *= utileria(p-vec2(-6.,4.))*utileria(p-vec2(-1.,-5.1));
	contact *= utileria(p-vec2(7.,-9.))*utileria(p-vec2(-10.,-3.));
	float wall = 1.-smoothstep(14.1,15.88,abs(p.y));
	contact *= mix(.36,1.,wall);
	ALBEDO = base*contact;
	AO = contact;
	AO_LIGHT_AFFECT = .47;
	ROUGHNESS = clamp(.48+.34*(dust.a-.49)+.22*(grain.a-.5)-.22*oil+.19*cut+.14*paint+.27*(1.-interior),.22,.93);
	SPECULAR = .049+.35*interior;
	vec2 bump = (grain.rg-.5)*.68+(dust.rg-.5)*.37+(wear.rg-.5)*.18;
	bump += (edge-cut)*sign(fract(cell+.5)-.5)*vec2(step(joint.x,joint.y),step(joint.y,joint.x))*.24;
	NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(bump.x,0.,bump.y));
}
