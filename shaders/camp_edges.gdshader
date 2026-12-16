shader_type canvas_item;
render_mode unshaded;
varying vec4 tint;
void vertex(){ tint = COLOR; }
void fragment(){
	vec4 c = texture(TEXTURE,UV);
	// KEEP_ASPECT_COVERED crops the wide backdrop. Fade at the visible edges.
	vec2 aspect = vec2(textureSize(TEXTURE,0))/vec2(612.,312.);
	vec2 local = (UV-.5)*aspect/min(aspect.x,aspect.y)+.5;
	float x = min(local.x,1.0-local.x);
	float ridge = .345 + .016*sin(UV.x*17.) + .012*sin(UV.x*47.);
	c.a *= smoothstep(ridge-.078,ridge,UV.y)*smoothstep(.0,.065,x);
	float d = length((UV-vec2(.5,.75))*vec2(1.95,1.));
	c.rgb += vec3(.32,.095,.013)*exp(-9.*d)*(.8+.15*sin(TIME*9.)+.05*sin(TIME*21.));
	COLOR = tint*c;
}
