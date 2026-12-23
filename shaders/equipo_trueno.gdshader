shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D trama : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cuero : filter_linear_mipmap_anisotropic, repeat_enable;

// La pieza conserva las UV del atlas. En UV2 la parte entera de cada
// intervalo de dos unidades identifica el tejido y el resto da su posición.
uniform vec3 tono = vec3(1.);

void fragment() {
	float tipo = floor((UV2.x+.25)*.5);
	vec2 panel = UV2 - vec2(tipo*2.,0.);
	vec2 canto = min(panel,1.-panel);
	float borde = min(canto.x,canto.y);
	float cinta = float(tipo==1.);
	float costura = float(tipo==6.);
	float bordado = float(tipo==3.);
	float punto = float(tipo==5.);
	vec3 base = texture(atlas,UV).rgb;
	// La cinta está orientada de la espalda al pecho. El doblez del cuello
	// usa el ancho completo de cada mitad. El resto sigue el recorte del atlas.
	vec2 fino = mix(UV*11., panel*vec2(1.4,21.),cinta);
	fino = mix(fino, panel*vec2(11.,1.5),costura);
	vec4 hilo = texture(trama,fino);
	float luz = dot(base,vec3(.30,.59,.11));
	float bronce = float(tipo==4.)*smoothstep(.021,.11,base.r-base.b);
	float ancho = fwidth(panel.x);
	float surco = 1.-smoothstep(.014,.04+ancho,abs(canto.x-.105));
	float ribete = cinta*surco;
	float puntada = .5+.5*sin(panel.y*6.2831853*171.);
	puntada = mix(puntada,.5,smoothstep(.001,.0035,fwidth(panel.y)));
	float hilo_claro = ribete*puntada;
	float desgaste = cinta*(1.-smoothstep(.02,.19,canto.x))+.36*costura*smoothstep(.84,.99,panel.y);
	vec2 trama_xy = hilo.rg-.5;
	float canales = sin(panel.x*6.2831853*29.)*(1.-smoothstep(.009,.026,ancho));
	float sombra = mix(.8,1.,smoothstep(.0,.067,borde));
	base *= COLOR.rgb * (1.+.09*bordado+.08*punto+.19*cinta);
	base = mix(base,vec3(.27,.22,.135),.24*desgaste);
	base *= 1.+.72*hilo_claro-.21*ribete+.085*canales*cinta;
	ALBEDO = mix(tono,vec3(1.),max(cinta,bronce)) * base * sombra * mix(.95,1.06,hilo.a);
	AO = sombra*mix(.55,1.,hilo.a);
	AO_LIGHT_AFFECT = .33;
	vec2 detalle = trama_xy*(.46+.18*cinta+.14*bordado);
	detalle.x += .08*cinta*canales;
	detalle.y += .09*hilo_claro;
	NORMAL_MAP = vec3(.5+detalle*(1.-.72*bronce),1.);
	ROUGHNESS = mix(clamp(hilo.b+.04*punto-.07*cinta-.12*desgaste-.15*luz,.53,.97),.39,bronce);
	METALLIC = .74*bronce;
	SPECULAR = .28+.12*bordado;
	if (tipo>=10.) {
		// Campera, camisa, corbata, badana y elástico de servicio.
		vec2 uv = panel * (tipo==10. ? vec2(3.1,2.36) : vec2(1.45,1.));
		vec4 detalle_tela = texture(trama,uv);
		float arruga = .29;
		ALBEDO = COLOR.rgb * sombra * (.62+.45*detalle_tela.a);
		ROUGHNESS = .54+.36*detalle_tela.b;
		SPECULAR = .23;
		if (tipo==10. || tipo==13.) {
			float surco_borde = borde-.06;
			float pixel = fwidth(surco_borde);
			float linea = (1.-smoothstep(.002,.023+pixel,abs(surco_borde)))*(1.-smoothstep(.024,.15,pixel));
			vec2 dir = canto.x<canto.y ? vec2(0.,1.) : vec2(1.,0.);
			float costura_u = dot(panel,dir);
			float paso = sin(costura_u*6.2831853*37.)*(1.-smoothstep(.007,.016,fwidth(costura_u)));
			ALBEDO *= 1.+linea*(.34*paso-.21);
			ALBEDO += .0065*(1.-smoothstep(.0,.032,borde));
			detalle_tela.rg += linea*sign(surco_borde)*dir.yx*sign(panel-.5)*.32;
			RIM = .14;
			RIM_TINT = .94;
			if (tipo==13.) {
				detalle_tela = texture(cuero,uv);
				ALBEDO *= vec3(1.14,.93,.87)*(.58+.57*detalle_tela.a);
				ROUGHNESS = .31+.30*detalle_tela.b;
				SPECULAR = .38;
				arruga = .54;
				RIM = .0;
			}
		} else if (tipo==11.) {
			// Popelina celeste, de grano más fino que la sarga.
			detalle_tela = texture(trama,uv*2.3);
			ALBEDO = COLOR.rgb*vec3(.87,.94,1.)*sombra*(.84+.16*detalle_tela.a);
			ROUGHNESS = .73;
			arruga = .18;
		} else if (tipo==12.) {
			// Un brillo suave recorre la pala y cambia al girarse el nudo.
			float sesgo = panel.y+.32*panel.x;
			float seda = sin(192.*sesgo)*(1.-smoothstep(.009,.019,fwidth(sesgo)));
			ALBEDO *= vec3(.78,.81,.91)*(1.+.12*seda);
			ROUGHNESS = .53-.043*seda;
			SPECULAR = .36;
			arruga = .14;
		} else if (tipo==14.) {
			ALBEDO *= .85+.3*canales;
			detalle_tela.x += .43*canales;
		}
		NORMAL_MAP = vec3(.5+arruga*(detalle_tela.rg-.5),1.);
	} else if (tipo==7.) {
		// Canalé del suéter. Suavizar las estrías en los planos largos.
		float visible = 1.-smoothstep(.002,.006,ancho);
		float arg = panel.x*6.2831853*98.;
		ALBEDO *= 1.+.22*visible*cos(arg);
		NORMAL_MAP.x += visible*.17*sin(arg);
		ROUGHNESS = .91;
	} else if (tipo>=8.) {
		bool solapa = tipo==8.;
		vec2 patron = solapa ? panel*vec2(5.,.67) : UV*10.;
		vec4 piel = texture(cuero,patron);
		// La costura sigue el canto, incluso en la curva de la nuca.
		float linea = solapa ? abs(panel.y-.665) : abs(borde-.07);
		float canal = 1.-smoothstep(.005,.025+fwidth(linea),linea);
		float puntadas = sin(panel.x*6.2831853*133.)*(1.-smoothstep(.001,.004,ancho));
		float roce = solapa ? smoothstep(.61,.86,panel.y) : 1.-smoothstep(.0,.11,borde);
		ALBEDO = tono*base*mix(.79,1.13,piel.a)*(1.+.18*roce+canal*(.27*puntadas-.22));
		AO = sombra*piel.a;
		NORMAL_MAP = vec3(.5+(piel.rg-.5)*.33,1.);
		ROUGHNESS = clamp(piel.b+.03-.09*roce+.05*canal,.41,.76);
		SPECULAR = .4;
	}
}
