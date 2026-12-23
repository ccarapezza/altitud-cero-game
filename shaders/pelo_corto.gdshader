shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/fibras.gdshaderinc"

uniform float canas = 0.;
uniform vec3 tono_pelo = vec3(1.);

void fragment() {
	float fibra = fibras(UV*1000.,fwidth(UV.x)*1000.);
	ALBEDO = color_pelo_corto(fibra,UV.x,canas)*tono_pelo;
	ROUGHNESS = .68-.22*fibra;
	SPECULAR = .14;
}
