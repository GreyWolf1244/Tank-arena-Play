shader_type spatial;
// Dark arena floor with a glowing grid. Cheap enough for WebGL 2.

uniform vec3 base_color : source_color = vec3(0.045, 0.05, 0.09);
uniform vec3 line_color : source_color = vec3(0.15, 0.55, 0.95);
uniform vec3 major_color : source_color = vec3(0.85, 0.25, 0.95);
uniform float cell = 4.0;
uniform float line_width = 0.05;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float grid(vec2 p, float size, float width) {
	vec2 g = abs(fract(p / size - 0.5) - 0.5) * size;
	float d = min(g.x, g.y);
	float aa = fwidth(d) * 1.5;
	return 1.0 - smoothstep(width, width + aa, d);
}

void fragment() {
	float minor = grid(world_pos.xz, cell, line_width);
	float major = grid(world_pos.xz, cell * 5.0, line_width * 2.0);
	float fade = clamp(1.0 - length(world_pos.xz) / 140.0, 0.25, 1.0);
	ALBEDO = base_color;
	EMISSION = (line_color * minor * 0.35 + major_color * major * 0.9) * fade;
	ROUGHNESS = 0.55;
	METALLIC = 0.2;
}
