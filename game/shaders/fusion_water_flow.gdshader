shader_type canvas_item;
render_mode unshaded;
uniform sampler2D walkable_mask : filter_linear, repeat_disable;
uniform float age = 0.0;
varying vec2 world_pos;
varying vec4 tint;
void vertex() {
	tint = COLOR;
	world_pos = (MODEL_MATRIX * vec4(VERTEX,0.0,1.0)).xy;
}
void fragment() {
	vec2 uv = UV;
	float motion = sin(uv.x*31.0-age*16.0+sin(uv.y*12.0))*0.012;
	vec4 art = texture(TEXTURE, vec2(uv.x,clamp(uv.y+motion,0.0,1.0)));
	float streak = 0.78 + 0.22*sin(uv.x*26.0-age*13.0+uv.y*9.0);
	COLOR = vec4(art.rgb*streak,art.a)*tint;
	COLOR.a *= smoothstep(0.08,0.92,texture(walkable_mask,world_pos/vec2(2400.0,1600.0)).r);
}
