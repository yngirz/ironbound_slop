shader_type canvas_item;
render_mode unshaded;

float hash(vec2 p) {
	return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);
}
float noise(vec2 p) {
	vec2 i=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
void fragment() {
	vec2 uv=UV;
	vec2 p=uv*vec2(7.5,4.0);
	float drift=TIME*.085;
	float fog=noise(p+vec2(drift,-drift*.7))*.67+noise(p*2.7+vec2(-drift*1.1,drift))*.33;
	float edge=1.0-smoothstep(.15,.72,length((uv-.5)*vec2(1.0,.92)));
	vec3 blood=vec3(.39,.036,.053)*smoothstep(.31,.9,fog)*edge;
	float grain=hash(floor(uv*vec2(570,450)))*.014;
	COLOR=vec4(vec3(.029,.012,.022)+blood+grain,1.0);
}
