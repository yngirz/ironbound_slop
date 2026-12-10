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
	vec2 p = (UV-.5)*vec2(7.5,6.0);
	float drift = TIME*.07;
	float folds = noise(p*.96+vec2(drift,-drift*.55));
	float smoke = noise(p*1.6+vec2(folds*.7-drift,drift*.3));
	float veil = smoothstep(.40,.81,smoke*.72+folds*.28);
	COLOR=vec4(vec3(.43,.025,.055),veil*.27);
}
