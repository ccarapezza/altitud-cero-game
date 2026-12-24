shader_type sky;
#include "res://shaders/cielo_austral.gdshaderinc"
uniform vec3 luz = vec3(1.);

// Para el reflejo distante se aproxima el volumen del hangar. Los ventanales
// y el portón responden al ángulo de cámara sin capturar seis renders del set.
void sky() {
	vec3 r = EYEDIR;
	if (AT_CUBEMAP_PASS) {
		vec3 base = mix(vec3(.036,.040,.044),vec3(.023,.033,.047),smoothstep(-.15,.21,r.y));
		vec2 door = abs((r.zy/max(r.x,.01)-vec2(0.,.225))/vec2(.81,.397));
		float opening = 1.-smoothstep(.918,1.,max(door.x,door.y));
		base += vec3(.85,.75,.56)*opening*luz;
		vec2 panes = r.xy/max(abs(r.z),.01);
		float window = (1.-smoothstep(.074,.096,abs(panes.y-.32)))*(1.-smoothstep(.81,1.,abs(panes.x)));
		base += vec3(.71,.954,1.29)*window*smoothstep(.018,.065,abs(fract(panes.x*6.1)-.5))*luz;
		vec2 ceiling = r.xz/max(r.y,.01);
		vec2 grid = fract(ceiling*vec2(.91,.78)+.5)-.5;
		float lamp = (1.-smoothstep(.031,.059,length(grid)))*smoothstep(.34,.54,r.y);
		COLOR = base+lamp*vec3(4.8,4.38,3.31);
	} else {
		COLOR = austral_sky(r)*luz;
	}
}
