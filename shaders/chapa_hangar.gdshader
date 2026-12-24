shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D superficie : filter_linear_mipmap_anisotropic, repeat_enable;
// 0 estructura, 1 tren de aterrizaje, 2 equipo, 3 cristales, 4 chapa pintada, 5 playa exterior.
uniform int familia = 0;
uniform float claridad = 1.;
varying vec3 p;
varying vec3 eje;

void vertex() {
	p = VERTEX;
	eje = abs(NORMAL);
}

void fragment() {
	vec2 loc = eje.y>max(eje.x,eje.z) ? p.xz : (eje.x>eje.z ? p.zy : p.xy);
	vec4 fina = texture(superficie,loc*1.24);
	vec4 polvo = texture(superficie,loc*.139+p.y*.027);
	vec4 goteo = texture(superficie,loc*vec2(.71,.09));
	float vertical = 1.-eje.y;
	float zocalo = (1.-smoothstep(.0,.76,p.y))*(.73+.42*polvo.b);
	float occlusion = 1.-.32*zocalo;
	float metal = .19;
	float rough = .64;
	vec3 pintura = COLOR.rgb;
	vec3 base = pintura;
	float valor = dot(pintura,vec3(.24,.63,.13));
	float variacion = (polvo.a-.5)*.48+(fina.a-.5)*.35+.24*(polvo.b-.5);
	float corrosion = smoothstep(.59,.77,goteo.b*.62+fina.a*.38+zocalo*.11);
	float brillo = 0.;
	if (familia==3) {
		// Vidrios altos esmerilados con el borde sucio bajo la carpintería.
		vec2 celda = abs(fract((p.xy-vec2(-18.,5.7))/vec2(2.5,1.18))-.5)*2.;
		float marco = smoothstep(.78,1.,max(celda.x,celda.y));
		float vidrio = .81+.46*(polvo.b-.5)+.46*(goteo.a-.5)-.41*marco;
		base *= .28;
		EMISSION = vec3(.58,.80,.95)*vidrio*(.43+valor)*(.84+.39*smoothstep(-12.,11.,p.x))*claridad;
		rough = .21;
		metal = .03;
	} else if (familia==5) {
		metal = .04;
		rough = .87;
	} else if (familia==1) {
		bool goma = valor<.044 && pintura.r<.05;
		metal = goma ? .01 : .38;
		rough = goma ? .79 : .396;
		if (goma) {
			base *= .74;
			base += vec3(.032,.024,.019)*zocalo*(.21+polvo.a);
		} else {
			base *= .87;
			occlusion *= .79+.21*polvo.b;
			brillo = .28;
		}
	} else if (familia==0) {
		float canal = smoothstep(2.72,3.5,p.y)*vertical;
		float costura = abs(fract(2.*loc.x+.50)-.5);
		occlusion *= 1.-.26*(1.-smoothstep(.044,.184,costura))*canal;
		occlusion *= .73+.24*smoothstep(0.,4.86,p.y);
		base *= .89+.28*(goteo.a-.5)*vertical;
		rough = .59;
	} else {
		metal = .26;
		rough = .47;
		brillo = .17;
	}
	float desgaste = corrosion*(.11+.29*zocalo);
	base = mix(base,vec3(.142,.072,.035),desgaste);
	base *= (1.+variacion)*occlusion;
	ALBEDO = base;
	AO = occlusion;
	AO_LIGHT_AFFECT = .46;
	ROUGHNESS = clamp(rough+.16*(polvo.b-.5)+.37*(fina.a-.5)+desgaste,.23,.94);
	SPECULAR = .26+brillo;
	METALLIC = metal;
	vec2 relieve = (fina.rg-.5)*.30+(polvo.rg-.5)*.28;
	vec3 n = eje.y>max(eje.x,eje.z) ? vec3(relieve.x,0.,relieve.y) : (eje.x>eje.z ? vec3(0.,relieve.y,relieve.x) : vec3(relieve,0.));
	NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*MODEL_NORMAL_MATRIX*n);
}
