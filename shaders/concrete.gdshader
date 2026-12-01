shader_type spatial;
// Weathered concrete for barriers, walls and bunkers, with an optional painted stripe
// between two world heights. Procedural, no textures.

uniform vec3 base_color : source_color = vec3(0.66, 0.65, 0.62);
uniform vec3 stripe_color : source_color = vec3(0.78, 0.13, 0.12);
uniform float stripe_min = -10.0;
uniform float stripe_max = -10.0;
uniform float grime = 0.35;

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
	float n = vnoise(wp * 0.7) * 0.5 + vnoise(wp * 2.9) * 0.3 + vnoise(wp * 9.0) * 0.2;
	vec3 col = base_color * (0.8 + 0.32 * n);
	float low = clamp(1.0 - wp.y * 0.45, 0.0, 1.0);
	col *= 1.0 - low * grime * 0.5;
	float in_stripe = step(stripe_min, wp.y) * step(wp.y, stripe_max);
	float chip = smoothstep(0.6, 0.78, vnoise(wp * 3.5));
	col = mix(col, stripe_color * (0.85 + 0.25 * n), in_stripe * (1.0 - chip * 0.7));
	ALBEDO = col;
	ROUGHNESS = 0.9;
	METALLIC = 0.0;
}
