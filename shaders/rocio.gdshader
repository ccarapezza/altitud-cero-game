shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, world_vertex_coords, depth_draw_never;

// Partículas en el espacio del mundo. El volumen se recicla fuera del
// campo visible y cada traza mide el desplazamiento en una breve exposición.
uniform vec3 velocity;
uniform float intensity;
varying float strength;

void vertex() {
	vec3 cell = INSTANCE_CUSTOM.xyz * 32.0;
	vec3 relative = mod(cell - CAMERA_POSITION_WORLD + 16.0, 32.0) - 16.0;
	float dist = length(relative);
	vec3 side = cross(velocity, relative);
	side /= max(length(side), 0.001);
	float width = mix(.009, .028, INSTANCE_CUSTOM.w);
	float exposure = mix(.009, .025, INSTANCE_CUSTOM.w);
	vec3 center = CAMERA_POSITION_WORLD + relative;
	VERTEX = center + velocity * (UV.y - .5) * exposure + side * (UV.x - .5) * width;
	strength = intensity * smoothstep(2.5, 5.0, dist) * (1.0 - smoothstep(10.0, 16.0, dist));
	strength *= smoothstep(0.0, 1.5, center.y);
}

void fragment() {
	vec2 edge = abs(SCREEN_UV * 2.0 - 1.0);
	float outer = smoothstep(.32, .90, max(edge.x, edge.y));
	float profile = max(0., 1.0 - abs(UV.x * 2.0 - 1.0));
	ALBEDO = vec3(.84, .92, 1.);
	ALPHA = strength * outer * profile * (1.0 - pow(abs(UV.y * 2.0 - 1.0), 2.0));
}
