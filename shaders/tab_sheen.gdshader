shader_type canvas_item;
render_mode unshaded;

void fragment() {
	float sweep = fract(TIME * 0.21) * 1.9 - 0.45;
	float band = 1.0 - smoothstep(0.0, 0.30, abs(UV.x + UV.y * 0.24 - sweep));
	float edge = max(1.0 - smoothstep(0.0, 0.11, UV.y), smoothstep(0.89, 1.0, UV.y));
	float fade = smoothstep(0.0, 0.10, UV.x) * (1.0 - smoothstep(0.90, 1.0, UV.x));
	COLOR = vec4(1.0, 0.77, 0.48, (0.033 + 0.14 * band) * fade * (0.20 + 0.80 * edge));
}
