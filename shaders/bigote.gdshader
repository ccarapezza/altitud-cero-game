shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled, depth_prepass_alpha;
#include "res://shaders/fibras.gdshaderinc"

// Dos mitades apoyadas en la piel. La UV crece del surco a cada comisura.
// Integrar cada hebra a distancia evita que la silueta titile al hablar.
void fragment() {
	vec2 mm = UV * vec2(26.,11.);
	mm.x += mm.y*(.21+.23*UV.x);
	float ancho = fwidth(mm.x);
	float fibra = fibras(mm,ancho);
	float variacion = fibra*1.25;
	float borde = min(min(UV.y,1.-UV.y), min(UV.x*5.8,(1.-UV.x)*2.35));
	float paso = clamp(fwidth(borde),.02,.21);
	float raiz = smoothstep(.05,.85,UV.y);
	ALPHA = smoothstep(-paso,.29+paso,borde+.23*fibra)*(.91+.06*raiz);
	ALBEDO = COLOR.rgb*(1.53+variacion-.34*raiz);
	ROUGHNESS = .76 - .17*fibra;
	SPECULAR = .14;
}
