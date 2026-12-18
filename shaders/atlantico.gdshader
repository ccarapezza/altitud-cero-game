shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
#include "res://shaders/cielo_austral.gdshaderinc"

uniform sampler2D waves : repeat_enable, filter_linear_mipmap;
uniform sampler2D ripples : repeat_enable, filter_linear_mipmap;
uniform sampler3D cloud_field : filter_linear, repeat_enable;
uniform vec3 cloud_shadow; // desplazamiento UV y escala por metro
uniform vec4 trains[9]; // kx, kz, amplitud en metros, fase al instante actual
uniform float meters = 4.;
uniform float seconds;
uniform float lod;
uniform float drift;
uniform float weather;
uniform vec3 aircraft_position;
uniform vec2 aircraft_forward = vec2(1.,0.);
uniform float impact_seconds = -1.;
uniform vec2 ship_position = vec2(-8000.,0.);

varying vec3 world;
varying vec2 gradient;
varying float breaking;

void vertex() {
	// Malla continua. 62 cm en el centro, varios metros a media distancia.
	// Las últimas ocho filas prolongan la superficie hasta el horizonte.
	vec2 n = round(abs(VERTEX.xz));
	n -= mod(n,vec2(2.))*min(lod,1.);
	n -= mod(n,vec2(4.))*max(0.,lod-1.);
	vec2 n2 = n*n;
	vec2 rim = max(n - 96., vec2(0.));
	vec2 horizontal = sign(VERTEX.xz) * (.62*n + .0000048*n2*n2 + 3.5*rim*rim*rim*rim);
	VERTEX.xz = horizontal / meters;
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	vec2 p = (world.xz + vec2(drift,0.)) * meters;
	float step_m = (.62 + .0000192 * max(n2.x*n.x,n2.y*n.y)) * exp2(lod);
	float height = 0.;
	gradient = vec2(0.);
	breaking = 0.;
	// Desvanecer cada frecuencia antes de que la grilla deje de resolverla.
	// La derivada analítica conserva el brillo incluso al cruzar triángulos.
	if (max(n.x,n.y) < 97.) {
		for (int i = 0; i < 9; i++) {
			vec4 wave = trains[i];
			float k = length(wave.xy);
			float level = 1. - smoothstep(.76, 1.82, step_m * k);
			float phase = dot(p,wave.xy) + wave.w;
			float s = sin(phase);
			float amp = wave.z * level;
			height += amp * (s + .22*(s*s - .5));
			gradient += wave.xy * (amp*cos(phase) * (1. + .44*s));
			breaking += s * amp * k;
		}
	}
	VERTEX.y = height / meters;
	world.y = VERTEX.y;
}

void fragment() {
	vec2 p = (world.xz + vec2(drift,0.)) * meters;
	vec3 sight = world - CAMERA_POSITION_WORLD;
	float dist = length(sight);
	vec3 ray = sight / max(dist,.001);
	float range_m = dist * meters;
	vec2 wind = vec2(.864,-.504);
	vec2 uv = vec2(dot(wind,p),dot(vec2(-wind.y,wind.x),p));
	// Mar corto, rizado y espuma arrastrada. Las tres escalas filtran con mipmaps.
	vec4 chop = texture(ripples, (uv - vec2(2.66,.18)*seconds) / 39.);
	vec4 fine = texture(ripples, (uv.yx - vec2(.31,1.22)*seconds) / vec2(10.,7.8));
	vec3 streak = texture(waves, (uv.yx - vec2(.35,3.9)*seconds) / vec2(184.,89.)).rgb;
	vec3 swell = texture(waves, (uv.yx - vec2(.8,6.4)*seconds) / vec2(1020.,640.), -.65).rgb;
	vec2 detail = (chop.rg - .5)*vec2(.57,.36) + (fine.gr - .5)*vec2(.34,.21);
	// Recuperar el rizado lejano y dispersar el reflejo al perder las olas cortas.
	float far = smoothstep(55.,420.,range_m);
	detail += far * ((streak.gb-.5)*vec2(.46,.31) + (swell.bg-.5)*.25);
	vec2 slope = gradient + (wind*detail.x + vec2(-wind.y,wind.x)*detail.y) * (1.+weather*.48);
	vec3 normal = normalize(vec3(-slope.x,1.,-slope.y));
	vec3 reflection = reflect(ray,normal);
	float facing = clamp(dot(-ray,normal),0.,1.);
	float fresnel = .035 + .965*pow(1.-facing, 4.5);
	vec3 sun = normalize(vec3(.75,.213,-.61));
	float glint = max(0.,dot(sun,reflection));
	float height = world.y * meters;

	// Los senos quedan a la sombra. La luz pasa por las crestas de cara al sol.
	float backlight = smoothstep(-.4,1.,dot(ray,sun));
	float shoulder = smoothstep(-.9,1.6, height+.65*(swell.g-.5));
	vec3 water = mix(vec3(.008,.033,.056),vec3(.022,.105,.124),shoulder);
	water += vec3(.01,.082,.068)*backlight*smoothstep(.24,.49,breaking);
	vec3 sky = austral_sky(reflection);
	sky = mix(vec3(.083,.14,.177), sky, smoothstep(-.18,.18,reflection.y));
	vec3 sea = mix(water,sky * .76, fresnel);
	sea += vec3(1.,.79,.49) * (.105*pow(glint,20.) + (1.95-1.18*far)*pow(glint,455.));
	sea *= .77 + .43*swell.g;

	// Los frentes rompen por la pendiente acumulada. A distancia quedan
	// manchas de espuma orientadas por el viento cuando se filtra el relieve.
	float spray = chop.b*.53 + fine.b*.32 + streak.b*.15;
	float energy = breaking*.87 + .057*height - .28*dot(gradient,wind);
	energy += .25*(chop.a-.5) + .15*(fine.a-.5) + (streak.r-.5)*.34 + (swell.r-.5)*.16;
	float breaker = smoothstep(.275,.515,energy+.19*(spray-.5));
	float flecks = smoothstep(.562,.79,streak.r*.64 + swell.r*.36 + .095*weather);
	float patches = smoothstep(.63,.86,swell.r + .18*(streak.g-.5) + weather*.055);
	float foam = max(breaker, far*max(flecks*.88,patches*.7));
	foam *= clamp(.02+spray*1.21 + (streak.g-.5)*.63,0.,1.);

	// Espuma de proa y estela del mercante, en sus coordenadas de mundo.
	vec2 wake = world.xz - ship_position;
	float rail = abs(abs(wake.x) - (2.5-wake.y*.083) + streak.g - .5);
	foam = max(foam,(1.-smoothstep(.0,1.9,rail))*smoothstep(0.,12.,-wake.y)
		* (1.-smoothstep(22.,90.,-wake.y)) * (.35 + .66*spray));
	vec2 q = world.xz - aircraft_position.xz;
	vec2 track = vec2(dot(q,aircraft_forward),dot(q,vec2(-aircraft_forward.y,aircraft_forward.x)));
	if (impact_seconds >= 0.) {
		// Huella que se alarga según el rumbo y se rompe con las olas.
		float t = impact_seconds;
		float reach = 1. - exp(-4.5*t);
		vec2 wake_m = track*meters - vec2(8.*reach,0.);
		vec2 radius = vec2(3.+16.*reach,2.+8.*reach) + 4.*t;
		float r = length(wake_m/radius) + (streak.g-.5)*.42 + (chop.a-.5)*.25;
		float white = 1.-smoothstep(.68,1.12,r);
		white *= .96 - .58*smoothstep(.28,1.8,t)*(1.-smoothstep(.47,.92,r));
		foam = max(foam,white*clamp(.24+spray*1.25,0.,1.));
	}
	sea = mix(sea,vec3(.68,.79,.8) * (.8+.29*spray),foam);
	vec2 cloud_uv = world.xz * (meters*cloud_shadow.z) + cloud_shadow.xy;
	float light = textureLod(cloud_field,vec3(cloud_uv,.5/24.),0.).b;
	sea *= mix(vec3(.62,.71,.79),vec3(1.),light);

	float clearance = max(0.,aircraft_position.y-world.y);
	if (impact_seconds < 0.) {
		sea *= 1.-.63*(1.-smoothstep(.18,1.,length(track/vec2(1.9,1.55))))*(1.-smoothstep(2.,32.,clearance));
	}
	// La capa de bruma se ocupa del aire entre la cámara y la superficie.
	float horizon = max(smoothstep(930.,3220.,dist),1.-smoothstep(.0,.032,abs(ray.y)));
	horizon *= smoothstep(18.,175.,dist);
	sea *= 1.-weather*.29;
	ALBEDO = mix(sea, vec3(.354,.387,.411),horizon);
}
