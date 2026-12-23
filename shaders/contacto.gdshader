shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D foam : repeat_enable, filter_linear_mipmap;
uniform bool flash;
uniform bool dust;
varying vec2 drift;

void vertex() {
	float unit = length(MODEL_MATRIX[0].xyz);
	vec3 center = MODEL_MATRIX[3].xyz;
	drift = fract(center.xz*vec2(.19,.23)) + center.y*vec2(.04,.12);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0]*unit,
		INV_VIEW_MATRIX[1]*unit, INV_VIEW_MATRIX[2]*unit, MODEL_MATRIX[3]);
}

void fragment() {
	vec2 edge = UV*2.-1.;
	float profile = max(0.,1.-dot(edge,edge));
	vec4 foam_tex = texture(foam,drift+UV*vec2(.48,.84));
	float bubbles = smoothstep(.36,.91,foam_tex.b*.55+foam_tex.a*.45+.21*profile);
	float froth = profile*(.08 + bubbles*.85);
	ALBEDO = mix(vec3(.31,.45,.51),vec3(1.,.97,.89),foam_tex.g*.49+.39*profile);
	if (dust) {
		ALBEDO = vec3(.37,.30,.23);
	}
	if (flash) {
		ALBEDO = mix(vec3(.42,.08,.01),vec3(3.5,1.9,.34),profile*COLOR.a);
	}
	ALPHA = COLOR.a * (flash ? profile : froth);
}
