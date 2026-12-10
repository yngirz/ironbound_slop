shader_type canvas_item;
varying vec4 vertex_tint;
void vertex() { vertex_tint = COLOR; }
void fragment() {
	vec4 art = texture(TEXTURE,UV);
	float gray = dot(art.rgb,vec3(.2126,.7152,.0722));
	COLOR = vec4(vec3(gray*.55+.025),art.a)*vertex_tint;
}
