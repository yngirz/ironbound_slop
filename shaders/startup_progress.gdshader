shader_type canvas_item;
render_mode unshaded;

uniform float completion : hint_range(0,1) = 0.0;
uniform bool scanning = true;

void fragment() {
	vec2 uv = UV;
	float bevel = smoothstep(.02,.19,uv.y)*(1.-smoothstep(.77,.98,uv.y));
	float edge = max(step(uv.x,.004), max(step(.996,uv.x),max(step(uv.y,.08),step(.92,uv.y))));
	vec3 metal = mix(vec3(.36,.17,.082),vec3(.83,.57,.27),1.-uv.y);
	vec3 base = vec3(.045,.018,.024)+.034*bevel;
	float fill = step(uv.x,completion)*step(.001,completion)*bevel;
	float sweep = fract(TIME*.48)*1.24-.12;
	float flare = exp(-abs(uv.x-sweep)*24.);
	vec3 amber = mix(vec3(.78,.16,.037),vec3(1.,.76,.31),(1.-smoothstep(.18,.93,uv.y)));
	amber += vec3(.55,.35,.13)*(.64*flare+.42*exp(-abs(uv.x-completion)*115.));
	vec3 result = mix(base,amber,fill);
	if (scanning) {
		result += vec3(.40,.16,.04)*flare*bevel;
	}
	COLOR = vec4(mix(result,metal,edge),1.0);
}
