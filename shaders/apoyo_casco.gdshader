shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, fog_disabled;

// El centro se apoya en las dos orejeras, con una abertura bajo el visor.
void fragment() {
	vec2 p = (UV-.5)*vec2(2.,1.8);
	float borde = length(vec2(abs(p.x)-.47,p.y+.012)*vec2(1.7,.97));
	float sombra = .39*(1.-smoothstep(.065,.38,borde));
	sombra += .32*(1.-smoothstep(.24,.87,length(p+vec2(.0,.09))));
	ALBEDO = vec3(.016,.009,.003);
	ALPHA = sombra;
}
