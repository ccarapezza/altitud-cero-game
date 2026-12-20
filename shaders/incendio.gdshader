shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap;
uniform bool flame;
varying vec2 offset;

void vertex() {
	float unit = length(MODEL_MATRIX[0].xyz);
	vec3 center = MODEL_MATRIX[3].xyz;
	offset = fract(center.xz*vec2(.21,.17)) + vec2(0.,center.y*.26);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0]*unit,
		INV_VIEW_MATRIX[1]*unit,INV_VIEW_MATRIX[2]*unit,MODEL_MATRIX[3]);
}

void fragment() {
	vec2 edge = UV*2.-1.;
	vec4 noise = texture(noise_map,offset+UV*vec2(.42,.58));
	float density = clamp(1.-dot(edge,edge)+.82*(noise.a+noise.g-1.),0.,1.);
	float heat = density*COLOR.a;
	if (flame) {
		ALBEDO = mix(vec3(.41,.022,.002),vec3(2.9,.45,.015),smoothstep(.13,.52,heat));
		ALBEDO += vec3(1.2,1.1,.32)*smoothstep(.52,.93,heat);
	} else {
		ALBEDO = mix(vec3(.025,.021,.018),vec3(.15,.14,.13),noise.g*(1.-heat));
	}
	ALPHA = heat*(flame ? .93 : .68);
}
