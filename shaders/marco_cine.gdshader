shader_type canvas_item;
render_mode unshaded;
// Soporte óptico para los rótulos. Se compone detrás de la conversación.
// No utiliza la textura de pantalla ni introduce ruido temporal.
void fragment(){
	vec2 p = UV*2.-1.;
	float borde = smoothstep(.4,1.96,dot(p,p));
	float arriba = (1.-smoothstep(.0,.245,UV.y))*(1.-.5*sin(UV.x*PI));
	float abajo = smoothstep(.705,.985,UV.y);
	float density = 1.-(1.-.232*borde)*(1.-.89*arriba)*(1.-.93*abajo);
	float grano = fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))));
	COLOR = vec4(.012,.038,.059,density+(grano-.5)*.006);
}
