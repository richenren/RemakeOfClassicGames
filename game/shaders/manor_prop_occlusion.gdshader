shader_type canvas_item;
render_mode unshaded;
uniform sampler2D walkable_mask : filter_linear, repeat_disable;
uniform vec2 world_size = vec2(2400.0,1600.0);
uniform vec3 fields[16];
uniform int field_count = 0;
varying vec2 world_pos;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX,0.0,1.0)).xy;
}
void fragment() {
	float cover = 0.0;
	for (int i=0;i<16;i++) {
		if (i>=field_count) { break; }
		float d = distance(world_pos,fields[i].xy);
		cover = max(cover,1.0-smoothstep(fields[i].z*0.55,fields[i].z,d));
	}
	float open = smoothstep(0.08,0.92,texture(walkable_mask,world_pos/world_size).r);
	// Only overhang pixels above accessible ground are locally softened.
	COLOR.a *= 1.0-cover*open*0.42;
}
