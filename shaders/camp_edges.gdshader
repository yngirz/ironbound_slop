shader_type canvas_item;
render_mode unshaded;
void fragment(){
	vec4 c = texture(TEXTURE,UV);
	float x = min(UV.x,1.0-UV.x);
	float ridge = .48 + .045*sin(UV.x*17.) + .026*sin(UV.x*47.);
	c.a *= smoothstep(ridge-.19,ridge,UV.y)*smoothstep(.0,.12,x);
	float d = length((UV-vec2(.5,.75))*vec2(1.95,1.));
	c.rgb += vec3(.32,.095,.013)*exp(-9.*d)*(.8+.15*sin(TIME*9.)+.05*sin(TIME*21.));
	COLOR = c;
}
