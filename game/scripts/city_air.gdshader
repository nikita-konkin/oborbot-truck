shader_type spatial;
render_mode unshaded, fog_disabled, blend_add, depth_draw_never, cull_disabled;

#include "res://scripts/clouds.gdshaderinc"

uniform mat3 equator;
uniform float day;
uniform float storm;
uniform vec3 tint;
varying vec3 ray;
varying flat vec3 line;

void vertex() {
	line = MODEL_MATRIX[3].xyz - CAMERA_POSITION_WORLD;
	POSITION = vec4(VERTEX.xy, 0.0, 1.0);
	ray = mat3(INV_VIEW_MATRIX) * (INV_PROJECTION_MATRIX * POSITION).xyz;
}

float stardust(vec2 uv) {
	return texture(clouds, uv).r * 0.65 + texture(clouds, uv * 5.2).r * 0.35;
}

void fragment() {
	vec3 direction = normalize(ray);
	Air air = atmosphere(line, direction);
	vec2 offset = air.offset;
	float height = max(0.0, offset.y);
	float bank = air.density;
	float horizon = exp(-height / (710.0 + 0.12 * air.distance_m));
	vec3 sky = mix(vec3(0.023, 0.043, 0.075), vec3(0.060, 0.088, 0.138), bank);
	sky *= 0.48 + horizon * 0.65;
	vec2 d = vec2(offset.x / 715.0, height / (230.0 + 143.0 * bank));
	float amber = exp(-dot(d, d)) * (0.50 + bank * 0.6);
	vec3 glow = tint * amber * (1.0 - day * 0.79);
	ALBEDO = (sky + glow + vec3(0.052, 0.036, 0.023) * exp(-height / 238.0) * (1.0 - day)) * (1.0 - storm * 0.85);
	ALBEDO = (ALBEDO + vec3(0.083, 0.107, 0.137) * storm * horizon) * air.cover;
	vec3 celestial = equator * direction;
	float latitude = dot(vec3(-0.867637, -0.204671, 0.453119), celestial);
	float band = exp(-latitude * latitude * 49.0);
	vec2 dust = celestial.yz * 0.54 + celestial.x * vec2(0.19, 0.36);
	vec3 weights = pow(abs(celestial), vec3(4.0));
	weights /= dot(weights, vec3(1.0));
	vec3 grain = vec3(stardust(celestial.yz * 0.54), stardust(celestial.zx * 0.54), stardust(celestial.xy * 0.54));
	float light = mix(stardust(dust), dot(weights, grain), smoothstep(0.39, 0.78, direction.y));
	ALBEDO += vec3(0.025, 0.031, 0.045) * gain * air.clear * band * light * light * 1.5;
	ALPHA = 1.0;
}
