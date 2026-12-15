shader_type canvas_item;
render_mode unshaded;
uniform int difficulty = 0;
float wave(float a,float t){
	return sin(5.*a+t)*.055+sin(11.*a-t*2.)*.036+sin(23.*a+t*4.)*.019;
}
void fragment(){
	vec2 p=(floor(UV*vec2(76.,82.)) / vec2(76.,82.)-.5)*vec2(3.55,2.52);
	float r=length(p);
	float a=atan(p.y,p.x+.0001);
	float t=TIME*1.9;
	float edge=r-.88-wave(a,t);
	float ring=exp(-abs(edge)*13.);
	float arc=exp(-abs(edge+.09+wave(a+.2,t))*55.);
	float swirl=.5+.5*sin(a*3.+r*13.-t*3.+wave(a,t)*9.);
	float inside=1.-smoothstep(.76,.97,r);
	vec3 rgb=vec3(.11,.005,.054)+vec3(.46,.005,.045)*swirl*r;
	rgb+=vec3(1.,.04,.015)*(ring*2.+exp(-abs(edge)*4.))+vec3(1.,.68,.27)*(arc+ring*ring);
	float alpha=max(inside,exp(-abs(edge)*5.)*1.6);
	for(int i=0;i<3;i++){
		float k=float(i)*2.094+floor(t*4.)*2.4;
		float bolt=abs(sin(a-k+.14*sin(r*21.+k)+.065*sin(r*57.)));
		float flash=(1.-smoothstep(.0,.06,bolt))*smoothstep(.53,.82,r)*(1.-smoothstep(1.,1.24,r));
		rgb+=vec3(1.,.63,.47)*flash;
		alpha+=flash;
	}
	float base=length((p-vec2(.0,.97))*vec2(1.1,7.));
	rgb+=vec3(1.,.09,.025)*exp(-base*2.);
	vec3 tint = difficulty == 0 ? vec3(1.,.61,.08) : (difficulty == 1 ? vec3(1.,.24,.015) : vec3(1.,.006,.035));
	rgb = tint*rgb.r + vec3(.0,rgb.g,rgb.b);
	COLOR=COLOR*vec4(rgb,clamp(alpha+exp(-base*2.),0.,1.)*(1.-smoothstep(1.14,1.26,r)));
}
