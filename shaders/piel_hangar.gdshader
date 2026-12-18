shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform sampler2D albedo : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 tono : source_color;
uniform float barba : hint_range(0.0,1.0) = 0.55;

float zona(vec2 p, vec2 origen, vec2 radio) {
	return 1.0 - smoothstep(0.35,1.0,length((p-origen)/radio));
}

void fragment() {
	// En la malla hm08 el eje del rostro corre a lo largo de U.
	vec2 p = vec2(abs(UV.y-.5168),UV.x);
	float mejilla = zona(p,vec2(.052,.879),vec2(.048,.036));
	float menton = zona(p,vec2(.0,.928),vec2(.091,.04));
	float boca = zona(p,vec2(.0,.911),vec2(.03,.012));
	float frente = zona(p,vec2(.0,.807),vec2(.073,.038));
	float nariz = zona(p,vec2(.0,.866),vec2(.023,.032));
	float orbita = zona(p,vec2(.035,.848),vec2(.034,.018));

	// Separar el tono general del detalle del mapa para conservar los poros
	// y los pliegues al acercar la cámara. La textura también cubre las manos.
	vec3 color = texture(albedo,UV,-.35).rgb;
	vec3 suave = texture(albedo,UV,1.6).rgb;
	vec3 detalle = color-suave;
	color = max(color+detalle*.53,vec3(0.))*tono.rgb;
	color = mix(color,vec3(dot(color,vec3(.30,.59,.11))),.105);
	color *= vec3(.97,1.02,1.085);
	color *= 1.+vec3(.06,-.035,-.022)*(mejilla+.6*nariz);
	color *= 1.-vec3(.21,.14,.09)*menton*barba*(1.-boca);
	color *= 1.-vec3(.18,.21,.22)*orbita;
	color *= 1.+vec3(.09,-.075,-.056)*boca;
	ALBEDO = color;
	ROUGHNESS = clamp(.685-.11*nariz-.064*frente-.08*boca+.09*menton-.34*detalle.g,.42,.83);
	SPECULAR = .31;
}
