shader_type spatial;
// Corrugated, slightly rusty shipping container steel.

uniform vec3 paint : source_color = vec3(0.7, 0.15, 0.12);
uniform vec3 axis = vec3(0.0, 0.0, 1.0); // world axis the container runs along
uniform float pitch = 0.32;

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void fragment() {
	float along = dot(wp, axis);
	float ridge = 0.5 + 0.5 * sin(along / pitch * 6.2831);
	float rust = smoothstep(0.62, 0.85, vnoise(wp * 1.6) * 0.6 + vnoise(wp * 6.0) * 0.4);
	vec3 col = paint * (0.78 + 0.22 * ridge);
	col = mix(col, vec3(0.35, 0.2, 0.12), rust * 0.6);
	ALBEDO = col;
	ROUGHNESS = 0.6 + rust * 0.3;
	METALLIC = 0.35;
}
