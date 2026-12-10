shader_type canvas_item;
render_mode unshaded;

void fragment() {
	vec2 p = (UV - vec2(.5,.42)) * vec2(1.9,1.0);
	float halo = exp(-dot(p,p)*9.0);
	float rays = .5+.5*sin(atan(p.y,p.x)*12.0+length(p)*18.0+TIME*.3);
	vec3 rgb = mix(vec3(.032,.016,.026),vec3(.22,.047,.034),halo);
	rgb += vec3(.52,.20,.045)*halo*halo*(.32+.14*rays);
	float grain = fract(sin(dot(floor(UV*vec2(440.,190.)),vec2(12.9898,78.233)))*43758.5453);
	rgb += (grain-.5)*.021;
	for (int i=0; i<12; i++) {
		float n = float(i);
		float y = 1.0-fract(n*.149+TIME*(.046+mod(n,3.0)*.012));
		vec2 spark = vec2(fract(n*.381+.11)+sin(TIME*.8+n)*.027,y);
		float d = length((UV-spark)*vec2(2.0,1.0));
		float fade = sin(3.14159*y);
		rgb += vec3(1.,.51,.13)*fade*(.35*exp(-d*155.)+.65*exp(-d*630.));
	}
	COLOR = vec4(rgb,1.0);
}
