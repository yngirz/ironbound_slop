shader_type canvas_item;
uniform bool portrait = false;
void fragment() {
	vec3 c = COLOR.rgb;
	bool face = portrait ? (UV.x > .44 && UV.x < .69 && UV.y > .17 && UV.y < .28) : fract(UV.x * 4.0) > .69;
	if (face) {
		float gold = smoothstep(.045,.15,c.r-c.b)*smoothstep(.15,.38,c.r)*smoothstep(.01,.07,c.g-c.b);
		COLOR.rgb = mix(c,vec3(1.,.61+.36*c.g,.035+.13*c.b),gold);
	}
}
