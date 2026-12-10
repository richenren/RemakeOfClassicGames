shader_type canvas_item;
render_mode unshaded;
uniform sampler2D walkable_mask : filter_linear, repeat_disable;
uniform vec2 world_size = vec2(2400.0,1600.0);
uniform vec2 cast_origin = vec2(0.0);
uniform vec2 cast_direction = vec2(1.0,0.0);
uniform float front = 0.0;
uniform float age = 0.0;
uniform float half_width = 120.0;
uniform float max_reach = 340.0;
uniform float layer_alpha = 1.0;
uniform bool frozen_layer = false;
varying vec2 world_pos;

float ripple(vec2 p) {
	return sin(p.y*0.093+p.x*0.038)*0.55+sin(p.x*0.12-p.y*0.17)*0.45;
}
void vertex() {
	world_pos=(MODEL_MATRIX*vec4(VERTEX,0.0,1.0)).xy;
}
void fragment() {
	vec2 rel=world_pos-cast_origin;
	vec2 p=vec2(dot(rel,cast_direction),dot(rel,vec2(-cast_direction.y,cast_direction.x)));
	float rough=ripple(p);
	float growth=1.0-smoothstep(front-12.0+rough*4.0,front+2.0,p.x);
	float sides=1.0-smoothstep(half_width-17.0+rough*5.0,half_width,abs(p.y));
	float extent=1.0-smoothstep(max_reach-12.0,max_reach,p.x);
	float forward=smoothstep(0.0,19.0+rough*8.0,p.x);
	float open=texture(walkable_mask,world_pos/world_size).r;
	float visibility=smoothstep(0.08,0.92,open)*growth*sides*extent*forward;
	float a=COLOR.a;
	vec3 rgb=COLOR.rgb;
	if (frozen_layer) {
		float dapple=smoothstep(-0.40,0.70,ripple(p*1.70));
		float thin_frost=(0.035+0.105*dapple)*(1.0-a);
		float ice_alpha=a*0.88;
		a=ice_alpha+thin_frost;
		rgb=(rgb*ice_alpha+vec3(0.58,0.70,0.77)*thin_frost)/max(a,0.001);
	}
	COLOR=vec4(rgb,a*visibility*layer_alpha);
}
