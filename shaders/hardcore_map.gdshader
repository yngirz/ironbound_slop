shader_type canvas_item;

uniform vec4 shadow_tint : source_color = vec4(0.27, 0.035, 0.08, 1.0);
uniform vec4 vein_tint : source_color = vec4(0.92, 0.26, 0.13, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 1.0;
uniform float inferno : hint_range(0.0, 1.0) = 0.0;

float grain(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 w = f * f * (3.0 - 2.0 * f);
	vec4 seeds = vec4(dot(i, vec2(77.1, 23.7))) + vec4(0.0, 77.1, 23.7, 100.8);
	vec4 v = fract(sin(seeds) * 43758.54);
	return mix(mix(v.x, v.y, w.x), mix(v.z, v.w, w.x), w.y);
}

void fragment() {
	vec2 uv = UV;
	vec2 warped = uv + 0.045 * vec2(grain(uv * 16.0), grain(uv * 18.0 + 4.0));
	float seam = sin(warped.x * 17.0 + warped.y * 19.0 + grain(warped * 21.0) * 2.1);
	float veins = (1.0 - smoothstep(0.018, 0.15, abs(seam))) * smoothstep(0.49, 0.79, grain(uv * 8.0));
	float edge = smoothstep(0.22, 0.71, length((uv - vec2(0.52, 0.5)) * vec2(1.0, 0.88)));
	float ash = pow(grain(uv * 28.0), 2.2);
	vec3 ink = mix(shadow_tint.rgb, vein_tint.rgb, veins);
	if (inferno > 0.0) {
		vec2 drift = uv + vec2(0.025, 0.08) * TIME;
		float ember = smoothstep(0.87, 0.98, grain(drift * vec2(73.0, 49.0)));
		float pulse = 0.84 + 0.16 * sin(TIME * 0.9 + uv.x * 5.0);
		COLOR = vec4(mix(ink, vein_tint.rgb, ember * 0.85), (0.18 + edge * 0.25 + veins * 0.55 * pulse + ember * 0.48) * intensity);
	} else {
		COLOR = vec4(ink, (0.18 + edge * 0.28 + veins * 0.42 + ash * 0.12) * intensity);
	}
}
