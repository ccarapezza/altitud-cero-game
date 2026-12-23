shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/fibras.gdshaderinc"

void fragment() {
	vec2 mm = UV*vec2(67.,142.);
	float fibra = fibras(mm,fwidth(mm.x));
	ALBEDO = COLOR.rgb*(.84+fibra);
	ROUGHNESS = .66-fibra*.27;
	SPECULAR = .16;
}
