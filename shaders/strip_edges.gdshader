shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

void fragment() {
	vec4 scene = texture(TEXTURE, UV);
	float edge = min(UV.x, 1.0 - UV.x);
	float step_y = floor(UV.y * 80.0);
	float notches = sin(step_y * 2.4) * 0.003 + sin(step_y * 0.46) * 0.004;
	float width = mix(0.055, 0.028, smoothstep(0.80, 0.94, UV.y));
	float fade = smoothstep(0.0, width + notches, edge);
	COLOR = scene * fade;
}
