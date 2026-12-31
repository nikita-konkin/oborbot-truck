uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;
uniform float gain = 1.0;

struct Air {
	vec2 offset;
	float distance_m;
	float density;
	float cover;
	float clear;
};

vec2 cloud_layers(vec2 uv) {
	float cloud = texture(clouds, uv).r * 0.64 + texture(clouds, uv * 3.19).r * 0.27
		+ texture(clouds, uv * 11.6).r * 0.09;
	return vec2(cloud, texture(clouds, uv * 0.48).r);
}

Air atmosphere(vec3 line, vec3 ray) {
	float distance_m = max(1200.0, length(line.xz));
	vec2 forward = line.xz / max(length(line.xz), 0.00001);
	vec2 view = ray.xz / max(length(ray.xz), 0.00001);
	float cosine = dot(forward, view);
	float sine = dot(vec2(-forward.y, forward.x), view);
	float angle = acos(clamp(cosine, -1.0, 1.0));
	float span = min(angle, 0.52);
	float across = sign(sine) * (tan(span) + (angle - span) * 1.33);
	float rise = ray.y / max(length(ray.xz) * cos(span), 0.16);
	vec2 offset = vec2(across, rise) * distance_m - vec2(0.0, line.y);
	vec2 wind = vec2(TIME * 0.0007, 0.21);
	vec2 uv = offset / vec2(8230.0, 2710.0) + wind;
	float dome = smoothstep(0.39, 0.78, ray.y);
	vec2 overhead = 2.4 * ray.xz / (1.0 + max(ray.y, 0.0)) + wind;
	vec2 layers = mix(cloud_layers(uv), cloud_layers(overhead), dome);
	float bank = smoothstep(0.06, 0.93, layers.x);
	float edge = 1.0 - smoothstep(0.42, 2.8, angle);
	float level = 0.08 + offset.y / (4200.0 + distance_m * 0.72);
	float rim = smoothstep(0.0, 0.12, level) * (1.0 - smoothstep(0.36, 1.0, level));
	float open_sky = smoothstep(0.025, 0.34, ray.y) * smoothstep(0.49, 0.96, max(angle, ray.y * 1.34));
	float cover_noise = mix(bank, layers.y, 0.53);
	float holes = open_sky * (1.0 - smoothstep(0.40, 0.81, cover_noise));
	float cover = edge * rim * (1.0 - holes * gain);
	float clear = smoothstep(0.035, 0.22, ray.y) * (1.0 - smoothstep(0.08, 0.80, cover));
	return Air(offset, distance_m, bank, cover, clear);
}
