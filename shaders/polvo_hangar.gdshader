shader_type spatial;
render_mode unshaded, shadows_disabled, blend_add, depth_draw_never, cull_disabled;
uniform float tiempo;
varying float luz;
void vertex(){
	vec3 centro = MODEL_MATRIX[3].xyz;
	float semilla = dot(centro,vec3(17.,4.13,48.));
	float t = tiempo*.47+semilla;
	centro += vec3(.079*sin(t*1.31)+.14*cos(t*.36),.09*cos(t),.132*sin(t*.69));
	float dist = length(CAMERA_POSITION_WORLD-centro);
	float r = (.0023+.0018*sin(semilla))*(1.+.085*dist);
	VERTEX = (VIEW_MATRIX*vec4(centro,1.)).xyz+VERTEX*r;
	MODELVIEW_MATRIX = mat4(1.);
	luz = (.58+.42*sin(t*2.))*(1.-smoothstep(4.,13.,dist))*smoothstep(.24,1.3,dist);
	luz *= mix(.32,1.,smoothstep(-.1,1.,INV_VIEW_MATRIX[2].x * -1.));
}

void fragment(){
	ALBEDO = vec3(1.,.82,.57);
	ALPHA = .42*luz*(1.-smoothstep(.04,.5,length(UV-.5)));
}
