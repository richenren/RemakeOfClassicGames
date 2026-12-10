shader_type canvas_item;
render_mode unshaded;
// Sample existing ground art, never SCREEN_TEXTURE (no viewport copy).
uniform sampler2D walkable_mask : filter_linear, repeat_disable;
uniform sampler2D stone_ground : filter_linear, repeat_disable;
uniform vec2 world_size = vec2(2400.0,1600.0);
uniform float progress = 0.0;
uniform bool frozen = false;
varying vec2 world_pos;
void vertex() {
	world_pos=(MODEL_MATRIX*vec4(VERTEX,0.0,1.0)).xy;
}
void fragment() {
	vec2 q=(UV-vec2(0.5))*2.2;
	vec4 art=texture(TEXTURE,UV);
	vec3 stone=texture(stone_ground,world_pos/world_size).rgb;
	float r=length(q);
	float irregular=sin(q.x*10.0+q.y*7.0)*0.07+sin(q.x*5.0-q.y*9.0)*0.10+sin(q.x*23.0-q.y*19.0)*0.025;
	float spread=mix(0.68,1.04,smoothstep(0.0,0.19,progress));
	float rim=1.0-smoothstep(spread-0.10,spread,r+irregular);
	float topology=0.80+0.20*smoothstep(0.10,0.56,art.a);
	float open=smoothstep(0.08,0.92,texture(walkable_mask,world_pos/world_size).r);
	float coverage=rim*topology*open;
	float opacity=smoothstep(0.0,0.075,progress)*(1.0-smoothstep(0.78,1.0,progress));
	float shore=smoothstep(spread-0.20,spread-0.08,r+irregular)*(1.0-smoothstep(spread-0.08,spread,r+irregular));
	// Darkened local stone with muted sky reflection; no flat blue fill.
	vec3 wet=stone*vec3(0.62,0.72,0.76)+vec3(0.045,0.062,0.072);
	// Basic puddle: only wet stone and a fixed soft gloss, no animated waves.
	float reflectance=0.05+0.09*smoothstep(0.15,0.55,dot(stone,vec3(0.299,0.587,0.114)));
	float chill=0.0;
	if (frozen) {
		// Preserve the approved Ice Array forming/condensing transition.
		reflectance=0.035+0.055*smoothstep(-0.5,0.8,sin(q.x*11.0+q.y*5.0-progress*2.5));
		wet=mix(wet,vec3(0.48,0.61,0.66),reflectance+shore*0.30);
		float d1=length((q-vec2(-0.21,0.14))*vec2(1.0,1.18));
		float d2=length((q-vec2(0.35,-0.24))*vec2(1.0,1.18));
		float ripple1=pow(max(0.0,sin(d1*34.0-progress*15.0)),14.0)*(1.0-smoothstep(0.18,0.78,d1));
		float ripple2=pow(max(0.0,sin(d2*31.0-progress*12.0)),14.0)*(1.0-smoothstep(0.1,0.46,d2));
		chill=smoothstep(0.015,0.32,progress);
		wet+=vec3(0.50,0.67,0.73)*(ripple1+ripple2)*0.26*(1.0-chill);
	} else {
		wet=mix(wet,vec3(0.44,0.53,0.55),reflectance+shore*0.18);
	}
	// Low translucent ice: pale hairline texture, darker stone still visible.
	float detail=smoothstep(0.08,0.72,art.a)*smoothstep(0.20,0.80,dot(art.rgb,vec3(0.299,0.587,0.114)));
	vec3 ice=mix(stone*vec3(0.87,0.94,1.0),vec3(0.70,0.76,0.79),0.30+detail*0.42+shore*0.16);
	ice+=vec3(0.10,0.10,0.10)*detail;
	vec3 result=mix(wet,ice,chill);
	COLOR=vec4(clamp(result,0.0,1.0),coverage*opacity*mix(0.92,0.88,chill));
}
