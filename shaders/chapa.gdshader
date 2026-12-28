shader_type spatial;
render_mode cull_disabled;

uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm : filter_linear_mipmap_anisotropic;

void vertex() {
	// Usar la misma proyección al escribir profundidad y al pintar la chapa
	// desde el primer cuadro, incluso al cambiar de avión en la portada.
	POSITION = (PROJECTION_MATRIX * MODELVIEW_MATRIX) * vec4(VERTEX, 1.0);
}

void fragment() {
	ALBEDO = texture(paint, UV).rgb;
	NORMAL_MAP = texture(relief, UV).rgb;
	vec3 finish = texture(orm, UV).rgb;
	AO = finish.r;
	ROUGHNESS = finish.g;
	METALLIC = finish.b;
}
