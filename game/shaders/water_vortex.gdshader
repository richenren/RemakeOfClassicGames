shader_type canvas_item;
render_mode unshaded;

uniform float age = 0.0;
uniform float opacity = 1.0;
uniform float phase = 0.0;
uniform float frozen = 0.0;
uniform sampler2D walkable_mask : filter_linear, repeat_disable;
uniform bool use_world_mask = false;
varying vec2 world_pos;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX,0.0,1.0)).xy;
}

void fragment() {
	// Backtrace through a differential angular flow, not a rigid sprite rotation.
	// Outer currents move slowly; near the central convergence they accelerate.
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float theta = r > 0.00001 ? atan(p.y, p.x) : 0.0;
	float spin = age * (0.72 + 2.45 * (1.0 - smoothstep(0.06, 0.95, r)));
	float ripple = sin(theta * 5.0 + r * 17.0 - age * 9.0 + phase);
	float radial = r + (0.026 * ripple + 0.018 * sin(theta * 9.0 - age * 6.0 + phase)) * smoothstep(0.03, 0.19, r) * (1.0 - smoothstep(0.80, 1.0, r));
	radial += age * 0.065 * smoothstep(0.02, 0.25, r) * (1.0 - smoothstep(0.68, 0.98, r));
	float angle = theta - spin + 0.075 * sin(r * 14.0 - age * 7.0 + phase) * smoothstep(0.04, 0.30, r);
	vec2 sample_uv = vec2(cos(angle), sin(angle)) * radial * 0.5 + 0.5;
	vec4 water = texture(TEXTURE, sample_uv);
	// Foam rises, breaks and brightens independently from the underlying water.
	float foam = smoothstep(0.33, 0.77, max(max(water.r, water.g), water.b));
	float crest = 0.86 + 0.14 * sin(r * 31.0 + theta * 4.0 + age * 10.0);
	water.rgb *= mix(vec3(1.0), vec3(0.88, 1.07, 1.14), frozen * 0.75);
	water.rgb *= mix(1.0, crest, foam);
	water.a *= opacity * (1.0 - smoothstep(0.91, 1.05, r));
	if (use_world_mask) {
		water.a *= smoothstep(0.08,0.92,texture(walkable_mask,world_pos/vec2(2400.0,1600.0)).r);
	}
	COLOR = water;
}
