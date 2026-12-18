shader_type sky;
#include "res://shaders/cielo_austral.gdshaderinc"

void sky() {
	COLOR = austral_sky(EYEDIR);
}
