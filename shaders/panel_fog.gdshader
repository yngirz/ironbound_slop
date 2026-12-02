shader_type canvas_item;
render_mode unshaded;

float grain(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float mist(vec2 p) {
	vec2 tile = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(grain(tile), grain(tile + vec2(1.0, 0.0)), f.x),
		mix(grain(tile + vec2(0.0, 1.0)), grain(tile + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 drift = vec2(TIME * 0.019, TIME * -0.009);
	vec2 p = UV * vec2(4.0, 6.0) + drift;
	vec2 warp = vec2(mist(p * 0.55), mist(p * 0.55 + 7.0));
	p += (warp - 0.5) * 2.4;
	float cloud = mist(p) * 0.60 + mist(p * 2.1 + 4.0) * 0.27 + mist(p * 4.2) * 0.13;
	float vignette = 1.0 - smoothstep(0.25, 0.85, distance(UV, vec2(0.48, 0.40)));
	float fine = grain(floor(UV * 290.0)) * 0.013;
	vec3 base = vec3(0.112, 0.058, 0.090);
	vec3 glow = vec3(0.167, 0.042, 0.075) * smoothstep(0.14, 0.85, cloud);
	COLOR = vec4(base + glow * (0.50 + 0.50 * vignette) + fine, 1.0);
}
