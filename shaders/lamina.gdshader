shader_type canvas_item;
render_mode unshaded;

// Papel de dibujo. La cuadrícula se mantiene centrada en la lámina al
// cambiar de relación de aspecto, incluso en los márgenes de un ultrawide.
uniform vec2 extent = vec2(1920., 1080.);

float ruling(vec2 p, float step_px) {
	vec2 d = abs(fract(p / step_px + 0.5) - 0.5) * step_px;
	return 1.0 - smoothstep(0.0, max(fwidth(p.x), 1.0), min(d.x, d.y));
}

void fragment() {
	vec2 p = (UV - 0.5) * extent + vec2(0., 104.);
	float pool = exp(-dot(p / vec2(740., 350.), p / vec2(740., 350.)));
	vec3 color = mix(vec3(.039,.098,.141), vec3(.164,.295,.354), pool);
	float grain = fract(52.982 * fract(dot(floor(FRAGCOORD.xy), vec2(.06711, .005837))));
	float paper = 1.0 - smoothstep(258., 338., abs(p.y));
	color += paper * (ruling(p, 32.) * .018 + ruling(p, 160.) * .024);
	COLOR = vec4(color + (grain - .5) * .021, 1.);
}
