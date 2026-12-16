shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_nearest;
uniform float opacity = 1.0;

void fragment() {
	// The transparent window contains a premultiplied composite of the entire battle and UI.
	COLOR = textureLod(scene, SCREEN_UV, 0.0) * opacity;
}