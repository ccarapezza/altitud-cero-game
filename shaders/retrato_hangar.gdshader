shader_type canvas_item;
render_mode unshaded;

// Las cuatro expresiones están registradas sobre el mismo encuadre.
// Mantener fija la silueta evita saltos en el pelo y el uniforme al hablar.
uniform vec2 cell;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 uv = vec2(.005,.002) + UV * vec2(.99,.962);
	vec4 bust = texture(TEXTURE,uv*.5);
	vec4 expression = texture(TEXTURE,(uv+cell)*.5);
	bool blink = cell.x > .5 && cell.y > .5;
	vec2 center = blink ? vec2(.56,.317) : vec2(.598,.504);
	vec2 radius = blink ? vec2(.25,.112) : vec2(.159,.139);
	float mask = 1. - smoothstep(.68,1.,length((uv-center)/radius));
	bust.rgb = mix(bust.rgb,expression.rgb,mask*expression.a);
	bust.a = smoothstep(.08,.95,bust.a);
	COLOR = bust*tint;
}
