shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D enamel : repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool bastidor = false;
varying vec3 p;
varying vec3 n;

void vertex(){
	p = VERTEX;
	n = NORMAL;
}

float linea(float d, float radio, float pixel) {
	return 1.-smoothstep(radio-pixel,radio+pixel,abs(d));
}

// Tres cifras recortadas a plantilla sobre el lateral. Las dos mitades de
// la pintura mantienen la orientación de lectura al rodear la pieza.
float rotulo(vec2 uv, float pixel) {
	vec2 q = vec2(uv.x-.11,uv.y-.022);
	float digit = floor(q.x/.045+.5);
	vec2 local = vec2(q.x-.045*digit,q.y);
	float top = linea(abs(local.y)-.024,.004,pixel);
	float side = linea(abs(local.x)-.014,.004,pixel);
	float bar = max(top,step(digit,.5)*linea(local.y,.0036,pixel));
	float reverse = sign(local.x)*sign(local.y)*sign(digit+.5);
	side *= max(step(.5,digit),step(reverse,0.));
	float mark = max(bar,side)*linea(local.x,.018,pixel)*linea(local.y,.028,pixel);
	mark *= (1.-linea(local.x,.0016,pixel))*step(abs(digit),1.);
	for(int i=0;i<3;i++) {
		float line = linea(q.y+.052+.013*float(i),.0035,pixel);
		mark = max(mark,line*linea(q.x,.057-.011*float(i),pixel));
	}
	return mark*(1.-smoothstep(.002,.012,pixel));
}

void fragment(){
	vec3 w = pow(abs(n),vec3(4.));
	w /= max(.001,w.x+w.y+w.z);
	vec4 dry = texture(enamel,p.zy*2.72)*w.x+texture(enamel,p.xz*2.72)*w.y+texture(enamel,p.xy*2.72)*w.z;
	vec4 stains = texture(enamel,p.xy*vec2(.86,1.43)+p.z*vec2(.32,.79));
	vec3 base = COLOR.rgb;
	float metal = .24;
	float occlusion = 1.;
	float pix = max(.00012,length(fwidth(p))*.4);
	if (bastidor) {
		metal = .52;
		occlusion = .48+.52*smoothstep(.0,.095,abs(p.z));
	} else {
		float exposed = smoothstep(.828,.853,p.x);
		metal += exposed*.41;
		float stripe = linea(p.x-.69,.046,pix);
		base = mix(base,vec3(.63,.392,.067),stripe);
		float left = rotulo(vec2(p.x,p.y),pix);
		float right = rotulo(vec2(.22-p.x,p.y),pix);
		float ink = mix(left,right,step(p.z,0.))*smoothstep(.2,.68,abs(n.z));
		base = mix(base,vec3(.75,.60,.22),ink*smoothstep(.2,.53,dry.a));
		float seam = min(abs(p.x+.447),abs(p.x-.497));
		occlusion *= 1.-.32*linea(seam,.003,pix);
		occlusion *= .96-.48*smoothstep(.04,.164,p.y);
		base *= .89+.11*smoothstep(-.018,.018,p.y);
	}
	float scratch = smoothstep(.6,.81,dry.a*.76+stains.b*.24);
	float dirt = smoothstep(.39,.74,stains.b*.6+dry.b*.4);
	base = mix(base,vec3(.244,.228,.188),scratch*.8);
	base *= .94+.41*(dry.a-.5)+.24*(stains.a-.5)-.29*dirt;
	ALBEDO = base*occlusion;
	METALLIC = metal+.25*scratch;
	ROUGHNESS = clamp(.43+.32*(dry.b-.5)+.18*dirt+.12*(stains.a-.5),.27,.78);
	SPECULAR = .48;
	vec3 bump = vec3(dry.rg-.5,stains.r-.5);
	NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*MODEL_NORMAL_MATRIX*bump*.27);
}
