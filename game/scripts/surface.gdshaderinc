// Shared sampling in world metres, so nothing stretches or shows its tile.
float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float cloud(vec2 p) {
	ivec2 cell = ivec2(floor(p));
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(vec2(cell)), hash(vec2(cell + ivec2(1, 0))), f.x),
		mix(hash(vec2(cell + ivec2(0, 1))), hash(vec2(cell + ivec2(1, 1))), f.x), f.y);
}

float drift(vec2 p) {
	return cloud(p) * 0.55 + cloud(p * 2.7 + 17.0) * 0.3 + cloud(p * 7.1 + 5.0) * 0.15;
}

vec2 turned(vec2 p) {
	return mat2(vec2(0.819, 0.574), vec2(-0.574, 0.819)) * p;
}

vec4 broken(sampler2D map, vec2 p, float size, float blend) {
	return mix(texture(map, p / size), texture(map, turned(p) / (size * 2.63) + 0.37), blend);
}

vec3 relief(vec4 map, float strength) {
	vec2 slope = (map.xy * 2.0 - 1.0) * strength;
	return vec3(slope.x, 0.0, -slope.y);
}

float frost(vec2 at, vec3 eye, float snow) {
	vec2 cell = at * 1.15;
	vec2 dx = dFdx(cell);
	vec2 dy = dFdy(cell);
	float area = dx.x * dy.y - dx.y * dy.x;
	float away = length(eye);
	if (away > 0.0 && away < 30.0 && snow > 0.0 && abs(area) > 1e-8) {
		vec2 seed = vec2(hash(floor(cell)), hash(floor(cell) + 71.0));
		vec2 offset = fract(cell) - (0.18 + 0.64 * seed);
		vec2 pixel = vec2(offset.x * dy.y - offset.y * dy.x, dx.x * offset.y - dx.y * offset.x) / area;
		float radius = dot(pixel, pixel);
		if (radius >= 1.38) {
			return 0.0;
		}
		float grain = (1.0 - smoothstep(0.10, 1.38, radius)) * snow * (1.0 - smoothstep(17.0, 30.0, away));
		vec2 tilt = fract(seed * vec2(15.7, 18.3)) - 0.5;
		vec3 facet = normalize(vec3(tilt.x, 0.31, tilt.y));
		grain *= smoothstep(0.80, 0.94, dot(facet, eye / away));
		return 0.45 * grain;
	}
	return 0.0;
}
