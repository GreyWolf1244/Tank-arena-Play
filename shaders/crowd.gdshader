shader_type spatial;
render_mode cull_disabled;
// Grandstand tiers with a painted-on crowd. The stands are a ring of stepped boxes around
// the field; this works out the row and seat from world position and draws fans on each
// riser (seen from the field) and shoulders on each tread (seen from above). Blue fans on
// the +Z half, red on the -Z half, mixed with neutrals. A slow cheering wave bobs some fans.

uniform float inner = 92.0;
uniform float depth = 1.4;
uniform float rise = 0.8;
uniform float base_h = 6.0;
uniform float aisle_every = 24.0;
uniform vec3 blue : source_color = vec3(0.12, 0.32, 0.78);
uniform vec3 red : source_color = vec3(0.78, 0.13, 0.12);
uniform vec3 concrete : source_color = vec3(0.6, 0.59, 0.56);

varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec3 shirt(float h, float h2, vec3 team) {
	if (h < 0.42) return team * (0.8 + 0.4 * h2);
	if (h < 0.58) return vec3(0.9);
	if (h < 0.72) return vec3(0.12, 0.12, 0.14);
	if (h < 0.82) return vec3(0.95, 0.75, 0.2);
	return vec3(0.25 + 0.5 * h2, 0.3 + 0.4 * fract(h2 * 7.0), 0.3 + 0.5 * fract(h2 * 13.0));
}

void fragment() {
	float ax = abs(wp.x);
	float az = abs(wp.z);
	bool ns = az > ax;
	float along = ns ? wp.x : wp.z;
	float outd = max(ax, az) - inner;
	vec3 radial = ns ? vec3(0.0, 0.0, sign(wp.z)) : vec3(sign(wp.x), 0.0, 0.0);
	float row = floor(outd / depth);
	vec3 team = wp.z > 0.0 ? blue : red;
	vec3 col = concrete * 0.85;
	float aisle = abs(fract(along / aisle_every + 0.5) - 0.5) * aisle_every;
	bool outward = dot(wn, radial) > 0.5;
	if (!outward && aisle > 0.9 && outd > 0.0) {
		float sw = 0.7;
		float seat = floor(along / sw);
		float u = fract(along / sw);
		float h = h21(vec2(seat, row));
		float h2 = h21(vec2(seat * 1.31 + 7.0, row * 0.77 + 3.0));
		bool occupied = h2 < 0.87;
		vec3 s = shirt(h, h2, team);
		vec3 seat_col = team * 0.45;
		if (abs(wn.y) < 0.5) {
			float v = fract((wp.y - base_h) / rise);
			float cheer = step(0.6, h21(vec2(seat * 0.37, row * 1.9)));
			v += 0.08 * cheer * max(0.0, sin(TIME * 2.5 - along * 0.08 + row * 0.25));
			col = seat_col;
			if (occupied) {
				if (u > 0.2 && u < 0.8 && v < 0.62) col = s;
				vec2 hd = vec2(u - 0.5, (v - 0.76) * 1.25);
				if (length(hd) < 0.15) col = vec3(0.55, 0.4, 0.3) * (0.6 + 0.6 * h);
			}
		} else {
			col = seat_col * 0.9;
			float t = fract(outd / depth);
			if (occupied && u > 0.18 && u < 0.82 && t < 0.5) col = s * 0.75;
		}
	}
	ALBEDO = col;
	ROUGHNESS = 0.85;
	METALLIC = 0.0;
}
