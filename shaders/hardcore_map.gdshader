shader_type canvas_item;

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
	vec3 ink = mix(vec3(0.27, 0.035, 0.08), vec3(0.92, 0.26, 0.13), veins);
	COLOR = vec4(ink, 0.18 + edge * 0.28 + veins * 0.42 + ash * 0.12);
}
