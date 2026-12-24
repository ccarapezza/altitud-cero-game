shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/fibras.gdshaderinc"

void fragment() {
	vec2 mm = UV*vec2(67.,142.);
	float ancho = fwidth(mm.x);
	float fibra = fibras(mm,ancho);
	// Grupos alineados con la guía. El brillo sigue la curva del mechón
	// incluso al perderse las fibras individuales en el plano general.
	float haz = fibra_ruido(vec2(mm.x*.58+sin(4.*UV.y),UV.y*3.))
			*(1.-smoothstep(.62,2.1,ancho));
	ALBEDO = COLOR.rgb*max(.29,.89+1.22*fibra+.56*haz);
	ROUGHNESS = clamp(.53-fibra*.25-.16*haz,.44,.78);
	ANISOTROPY = .64;
	ANISOTROPY_FLOW = vec2(.08*haz,1.);
	SPECULAR = .24;
}
