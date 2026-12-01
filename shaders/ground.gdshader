shader_type spatial;
// Weathered concrete arena floor: slab seams, stains, and painted team markings.
// Team 0 (+Z half) is blue, team 1 (-Z half) is red. Cheap enough for WebGL 2.

uniform vec3 concrete : source_color = vec3(0.44, 0.435, 0.42);
uniform vec3 blue : source_color = vec3(0.12, 0.32, 0.78);
uniform vec3 red : source_color = vec3(0.78, 0.13, 0.12);
uniform vec3 paint_white : source_color = vec3(0.88, 0.88, 0.86);
uniform float half_size = 90.0;
uniform float zone_radius = 12.0;
uniform float slab = 6.0;

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// 1 inside a band of half-width w around distance d = 0, antialiased.
float band(float d, float w) {
	float aa = fwidth(d) * 1.2;
	return 1.0 - smoothstep(w - aa, w + aa, abs(d));
}

float sd_star5(vec2 p, float r, float rf) {
	const vec2 k1 = vec2(0.809016994375, -0.587785252292);
	const vec2 k2 = vec2(-0.809016994375, -0.587785252292);
	p.x = abs(p.x);
	p -= 2.0 * max(dot(k1, p), 0.0) * k1;
	p -= 2.0 * max(dot(k2, p), 0.0) * k2;
	p.x = abs(p.x);
	p.y -= r;
	vec2 ba = rf * vec2(-k1.y, k1.x) - vec2(0, 1);
	float h = clamp(dot(p, ba) / dot(ba, ba), 0.0, r);
	return length(p - ba * h) * sign(p.y * ba.x - p.x * ba.y);
}

float sd_box(vec2 p, vec2 b) {
	vec2 d = abs(p) - b;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

void fragment() {
	vec2 p = wp.xz;
	// Concrete: per-slab tint, large stains, fine grain, dark seams.
	vec2 sid = floor(p / slab);
	vec2 f = fract(p / slab);
	vec2 e = min(f, 1.0 - f) * slab;
	float seam = 1.0 - smoothstep(0.03, 0.09, min(e.x, e.y));
	float stain = vnoise(p * 0.07) * 0.6 + vnoise(p * 0.31) * 0.4;
	float grain = vnoise(p * 3.7);
	vec3 col = concrete * (0.9 + 0.12 * hash(sid)) * (0.78 + 0.3 * stain) * (0.93 + 0.1 * grain);
	col *= 1.0 - seam * 0.4;

	// Darker gutter strip along the walls.
	float edge = half_size - max(abs(p.x), abs(p.y));
	col = mix(col, col * 0.55, 1.0 - smoothstep(1.2, 1.4, edge));

	vec3 team = p.y > 0.0 ? blue : red;
	float paint = 0.0;
	vec3 pcol = paint_white;

	// Team border line inside the gutter.
	float b = band(edge - 2.6, 0.3);
	pcol = mix(pcol, team, step(paint, b)); paint = max(paint, b);
	// Spawn boxes.
	float sb = band(sd_box(vec2(p.x, abs(p.y) - 72.0), vec2(32.0, 9.0)), 0.3);
	pcol = mix(pcol, team, step(paint, sb)); paint = max(paint, sb);
	// Lane lines from the spawns toward mid field.
	float lane = band(abs(p.x) - 46.0, 0.25) * step(18.0, abs(p.y)) * step(abs(p.y), 82.0);
	pcol = mix(pcol, team, step(paint, lane)); paint = max(paint, lane);
	// Center line, broken around the zone.
	float mid = band(p.y, 0.25) * step(zone_radius + 2.0, abs(p.x)) * step(abs(p.x), half_size - 2.6);
	pcol = mix(pcol, paint_white, step(paint, mid)); paint = max(paint, mid);

	// Capture zone: tinted disc, white rings, split star.
	float r = length(p);
	float disc = 1.0 - smoothstep(zone_radius - 0.05, zone_radius, r);
	col = mix(col, mix(col, team * 0.9, 0.35), disc);
	float ring = band(r - (zone_radius - 0.4), 0.4) + band(r - (zone_radius - 2.2), 0.15);
	float star = 1.0 - smoothstep(-0.05, 0.05, sd_star5(vec2(p.x, -p.y), 6.5, 0.45));
	float outline = band(sd_star5(vec2(p.x, -p.y), 6.5, 0.45), 0.25);
	float zp = clamp(ring + star, 0.0, 1.0);
	pcol = mix(pcol, paint_white, step(paint, zp)); paint = max(paint, zp);
	pcol = mix(pcol, team * 0.6, outline * (1.0 - star));
	paint = max(paint, outline);

	// Paint wears off with tyre/track traffic.
	float wear = smoothstep(0.55, 0.85, vnoise(p * 1.3) * 0.7 + grain * 0.3);
	paint *= 1.0 - wear * 0.65;
	col = mix(col, pcol * (0.85 + 0.15 * stain), paint);

	ALBEDO = col;
	ROUGHNESS = 0.92;
	METALLIC = 0.0;
	SPECULAR = 0.3;
}
