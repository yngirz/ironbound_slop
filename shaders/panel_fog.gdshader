shader_type canvas_item;
render_mode unshaded;

uniform sampler2D stone_texture : source_color, repeat_enable, filter_linear_mipmap;
uniform vec2 surface_size = vec2(620.0, 536.0);
uniform float tile_size = 485.0;
uniform float exposure = 1.0;

void fragment() {
	vec2 tile = UV * surface_size / vec2(tile_size);
	vec2 mirrored = 1.0 - abs(fract(tile * 0.5) * 2.0 - 1.0);
	vec3 stone = texture(stone_texture, mirrored).rgb;
	vec2 distance_from_center = UV - vec2(0.52, 0.44);
	float light = 1.13 - 0.40 * dot(distance_from_center, distance_from_center);
	COLOR = vec4(stone * light * exposure, 1.0);
}
