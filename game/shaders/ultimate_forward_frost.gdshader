shader_type canvas_item;
render_mode unshaded;
uniform sampler2D walkable_mask : filter_linear, repeat_disable;
uniform vec2 world_size = vec2(2400.0,1600.0);
uniform vec2 field_size = vec2(350.0,500.0);
uniform vec2 anchor_uv = vec2(0.017,0.522);
uniform float front = 0.0;
uniform float age = 0.0;
uniform float sector_cos = 0.694658;
uniform float max_reach = 335.0;
varying vec2 world_pos;

float ripple(vec2 p) {
	// Stable world-local detail: no TIME or scrolling of frozen areas.
	return sin(p.y*0.093+p.x*0.038)*0.55+sin(p.x*0.12-p.y*0.17)*0.45;
}
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX,0.0,1.0)).xy;
}
void fragment() {
	vec2 p=(UV-anchor_uv)*field_size;
	float radius=length(p);
	float direction_cos=p.x/max(0.01,radius);
	float rough=ripple(p);
	// Feather inside & just outside the true contact radius; branches, not a hard ring.
	float growth=1.0-smoothstep(front-14.0+rough*8.0,front+5.0+rough*8.0,radius);
	float sides=smoothstep(sector_cos-0.035,sector_cos+0.075+rough*0.025,direction_cos);
	float extent=1.0-smoothstep(max_reach-18.0,max_reach+5.0,radius);
	float forward=smoothstep(0.0,6.0,p.x);
	float open=texture(walkable_mask,world_pos/world_size).r;
	float visibility=smoothstep(0.08,0.92,open)*growth*sides*extent*forward;
	float build=smoothstep(0.0,18.0,front);
	float melt=1.0-smoothstep(2.13,3.10,age);
	float edge=(1.0-smoothstep(5.0,32.0,abs(radius-front)))*(1.0-smoothstep(1.12,1.35,age));
	float lum=dot(COLOR.rgb,vec3(0.2126,0.7152,0.0722));
	// Pale frost in the gaps softens the cracked sheet into matte icy ground.
	// Small mottling and irregular seams prevent a flat glass plate.
	float dapple=smoothstep(-0.40,0.70,ripple(p*1.70));
	float thin_frost=(0.07+0.16*dapple)*smoothstep(0.0,20.0,radius);
	float haze=edge*(0.08+0.11*smoothstep(-0.55,0.55,ripple(p+vec2(-age*52.0,0.0))));
	float ice_alpha=COLOR.a*mix(0.55,0.91,smoothstep(0.26,0.80,lum));
	float under_alpha=(thin_frost+haze)*(1.0-ice_alpha);
	vec3 ice_color=mix(COLOR.rgb,vec3(0.67,0.79,0.84),0.17+edge*0.30);
	vec3 frost_color=vec3(0.63,0.73,0.77);
	float a=ice_alpha+under_alpha;
	COLOR=vec4((ice_color*ice_alpha+frost_color*under_alpha)/max(a,0.001),a*visibility*build*melt);
}
