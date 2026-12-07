shader_type canvas_item;
render_mode unshaded;

uniform bool opaque_matte = true;
uniform bool placeholder = false;

void fragment() {
	vec4 art = COLOR;
	if (opaque_matte) {
		vec3 sample_color = texture(TEXTURE, UV).rgb;
		vec3 left_matte = texture(TEXTURE, vec2(TEXTURE_PIXEL_SIZE.x * 0.5, UV.y)).rgb;
		vec3 right_matte = texture(TEXTURE, vec2(1.0 - TEXTURE_PIXEL_SIZE.x * 0.5, UV.y)).rgb;
		float matte_distance = min(distance(sample_color, left_matte), distance(sample_color, right_matte));
		vec2 edge = min(UV, 1.0 - UV);
		float edge_distance = min(edge.x, edge.y);
		float matte_alpha = smoothstep(0.048, 0.22, matte_distance);
		float edge_alpha = smoothstep(0.0, 0.14, edge_distance);
		art.a *= edge_alpha * matte_alpha;
	}
	if (placeholder) {
		float brightness = dot(art.rgb, vec3(0.2126, 0.7152, 0.0722));
		art.rgb = vec3(brightness) * vec3(0.88, 0.78, 0.68);
		art.a *= 0.35;
	}
	COLOR = art;
}
