shader_type canvas_item;
render_mode unshaded;

uniform float phase;
uniform float strength;

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 w = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1, 0)), w.x),
		mix(hash2(i + vec2(0, 1)), hash2(i + vec2(1, 1)), w.x), w.y);
}

void fragment() {
	vec2 uv = UV;
	vec2 pixel = floor(uv * vec2(210.0, 44.0)) / vec2(210.0, 44.0);
	float turbulence = noise2(vec2(pixel.x * 23.0 - phase * 18.0, pixel.y * 6.5 + phase * 1.8));
	float tongues = noise2(vec2(pixel.x * 12.0 - phase * 10.0, pixel.y * 4.0 - phase * 2.0));
	float seam = sin(uv.x * 23.0 - phase * 15.0) * 0.037 * uv.x;
	float distance = abs(uv.y - 0.5 + seam);
	float radius = (0.155 + 0.13 * tongues + 0.078 * turbulence) * mix(0.52, 1.0, smoothstep(0.0, 0.17, uv.x));
	float silhouette = 1.0 - smoothstep(radius - 0.04, radius + 0.042, distance);
	float heat = clamp(1.0 - distance / (radius + 0.018) + (turbulence - 0.5) * 0.28, 0.0, 1.0);
	vec3 orange = mix(vec3(0.76, 0.075, 0.028), vec3(1.0, 0.46, 0.075), smoothstep(0.08, 0.57, heat));
	vec3 color = mix(orange, vec3(1.0, 0.95, 0.63), smoothstep(0.55, 0.94, heat));
	float haze = (1.0 - smoothstep(0.20, 0.48, distance)) * 0.24;
	float origin = smoothstep(0.0, 0.046, uv.x);
	COLOR = vec4(color, max(haze, silhouette * (0.70 + 0.28 * heat)) * origin * strength);
}
