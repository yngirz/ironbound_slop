shader_type canvas_item;
render_mode unshaded;
uniform vec4 ink : source_color;
uniform vec2 slot_size;
uniform float fade_width;
uniform sampler2D gem : filter_linear, repeat_enable;
uniform vec4 highlight : source_color;
float reflect_band(float offset) {
	return exp(-offset * offset);
}

void fragment() {
	vec2 dist = min(UV, 1.0 - UV) * slot_size;
	float inset = min(dist.x, dist.y) - 3.5;
	float outer_edge = smoothstep(-0.65, 0.30, inset);
	float t = clamp(inset / fade_width, 0.0, 1.0);
	float opacity = .95 * pow(1.0 - t, 1.68) * outer_edge;
	float along = dist.x > dist.y ? UV.x : UV.y;
	vec2 texture_uv = vec2(fract(along * 1.76 + 0.13), mix(0.27, 0.79, t));
	vec3 grain = texture(gem, texture_uv).rgb;
	float relief = max(grain.r, max(grain.g, grain.b));
	float detail = mix(.24, 1.0, relief);
	bool horizontal = dist.x > dist.y;
	float facing = horizontal ? (UV.y < .5 ? 1.0 : .49) : (UV.x < .5 ? .82 : .54);
	float streak = reflect_band((along - .30) / .16) + .66 * reflect_band((along - .77) / .075);
	float bevel = reflect_band((t - .19) / .113);
	float reflection = reflect_band((t - .42) / .20);
	float polished = facing * (bevel * (.17 + .67 * streak) + reflection * (.10 + .19 * streak));
	float shadow = 1.0 - .24 * reflect_band((t - .52) / .19) * (1.0 - .40 * streak);
	vec3 shaded = mix(ink.rgb * (0.28 + .72 * detail) * shadow, highlight.rgb, clamp(polished,0.0,.90));
	COLOR = vec4(shaded, opacity);
}
