shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

// El volumen se mueve con la tobera. Una sola cara por píxel, incluso
// visto desde atrás. La distorsión se desvanece antes de tocar el borde.
uniform sampler2D scene_color : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D turbulence : repeat_enable, filter_linear_mipmap;
instance uniform float power : hint_range(0., 1.) = .5;
instance uniform float age = 0.;
varying vec3 entry;
varying vec3 eye;

void vertex() {
	// Normalizar la caja a [-1, 1] para medir la distancia al eje del chorro.
	vec3 extent = abs(VERTEX);
	entry = VERTEX / extent;
	eye = inverse(MODELVIEW_MATRIX)[3].xyz / extent;
}

void fragment() {
	vec3 ray = normalize(entry - eye);
	vec3 p = entry - ray * dot(entry, ray);
	float plume = 1. - smoothstep(.04, .98, dot(p,p));
	vec2 uv = p.zy * .15 + vec2(p.x * .14 + age * .51, age * .043);
	vec2 flow = texture(turbulence, uv).rg - .5;
	flow += .42 * (texture(turbulence, uv * 1.85 - vec2(.28, .06)*age).gb - .5);
	vec2 offset = flow * vec2(VIEWPORT_SIZE.y / VIEWPORT_SIZE.x, 1.) * .012 * power;
	ALBEDO = texture(scene_color, SCREEN_UV + offset * plume).rgb;
	ALPHA = plume * smoothstep(.02, .48, power) * .83;
}
