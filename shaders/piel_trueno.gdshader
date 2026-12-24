shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

#include "res://shaders/fibras.gdshaderinc"
uniform sampler2D albedo : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// Datos lineales, sin conversión sRGB. Ver tools/piel_trueno.gd.
uniform sampler2D matiz : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relieve : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float canas = 0.;
uniform vec3 tono_pelo = vec3(1.);
uniform bool con_detalle = false;
uniform vec4 tono : source_color;
uniform float cierre = 0.;
uniform vec2 tension = vec2(0.);

float zona(vec2 p, vec2 centro, vec2 radio) {
	return 1. - smoothstep(.12,1.,length((p-centro)/radio));
}

void fragment() {
	// Isla de la cara hm08, en milésimas de UV. Las dos mejillas comparten
	// la referencia del tabique, pero conservan su variación de albedo.
	vec2 p = vec2(abs(UV.y-.5168),UV.x)*1000.;
	float orbita = zona(p,vec2(34.,833.),vec2(26.,19.));
	// La isla bucal empieza en V=.864, separada del cuello (máximo
	// .851). La pared del fondo también debe quedar en penumbra.
	float hueco = step(.857,UV.y)*step(.75,UV.x);
	vec2 atlas = (UV-vec2(.744,.3248))/vec2(.256,.384);
	vec2 margen = min(atlas,1.-atlas);
	float cara = smoothstep(0.,.035,min(margen.x,margen.y));
	if (!con_detalle) { cara = 0.; }
	vec4 color = texture(matiz,atlas);
	vec4 surco = texture(relieve,atlas);
	float gesto = mix(tension.x,tension.y,smoothstep(813.,825.,p.y));
	float borde = max(0.,p.x-32.);
	float raiz = 1. - smoothstep(774.,792.,p.y-.005*borde*borde);
	raiz *= smoothstep(708.,730.,p.y) * (1.-smoothstep(57.,72.,p.x));
	vec3 difuso = texture(albedo, UV, -.42).rgb;
	// El UV comprimido del párpado se despliega al cerrar. Atenuar la
	// sombra pintada en reposo y conservar el borde anclado a la malla.
	float tapa = zona(p,vec2(33.,834.),vec2(21.,7.));
	vec3 base = mix(difuso,textureLod(albedo,UV,3.6).rgb,tapa*cierre*.81);
	vec3 detalle = base-texture(albedo, UV, 1.88).rgb;
	vec3 piel = max(base+.46*detalle,vec3(0.))*tono.rgb;
	piel = mix(piel,vec3(dot(piel,vec3(.3,.59,.11))),.14);
	piel *= vec3(.953,.976,1.038);
	piel *= mix(vec3(1.),2.*color.rgb,cara);
	piel *= COLOR.rgb * (1.+.19*tapa*cierre) * (1.-.41*raiz);
	// El relieve acompaña la deformación. Poros y barba se integran en
	// los mipmaps durante los movimientos de la cámara del hangar.
	float pliegue = surco.a*(.045+.27*gesto);
	piel *= mix(1.,surco.b*(1.-pliegue),cara);
	NORMAL_MAP = vec3(.5+(surco.rg-.5)*cara*(1.-.74*orbita),1.);
	float borde_labio = smoothstep(.92,.98,UV.y);
	vec3 boca = mix(vec3(.006,.001,.0015),vec3(.052,.008,.006),borde_labio);
	ALBEDO = mix(piel,boca,hueco);
	ROUGHNESS = mix(mix(.64,color.a,cara),.92,hueco);
	SPECULAR = .32*(1.-hueco);
	SSS_STRENGTH = .135*(1.-hueco);
	// El pelo al ras del cuello está en la propia piel. El volumen de
	// Cabello aparece más arriba y usa la misma orientación del peine.
	float ancho_pelo = fwidth(UV2.x)*1000.;
	if (UV2.y > -.24) {
		float fibra = fibras(vec2(UV2.x*1000.,-UV2.y*11.),ancho_pelo);
		float peso = smoothstep(-.09,1.05,UV2.y+fibra*.76);
		ALBEDO = mix(ALBEDO,color_pelo_corto(fibra,UV2.x,canas)*tono_pelo,peso);
		SPECULAR = mix(SPECULAR,.14,peso);
		SSS_STRENGTH *= 1.-peso;
	}
}
