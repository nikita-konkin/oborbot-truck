shader_type spatial;

#define COAST
#include "res://scripts/snow_cover.gdshaderinc"

// Dark cracked floes with snow blown across them.
uniform sampler2D ice_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ice_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float level;
uniform vec2 shore;
uniform float day;
uniform float storm;

vec3 reflection(vec2 eye, vec2 ray, float ripple) {
	float reach = shore.x - eye.x;
	float path = ray.x / max(reach, 1.0);
	float z = eye.y - shore.y + ray.y / max(path, 0.0001);
	float shoreward = smoothstep(0.002, 0.093, path) * (1.0 - smoothstep(0.78, 1.0, path));
	float fade = 1.0 - smoothstep(1180.0, 1810.0, abs(z));
	float lamp = z / 30.0 + (ripple - 0.5) * 0.41;
	float gap = abs(fract(lamp) - 0.5);
	float blur = min(1.0, abs(dFdx(lamp)));
	float streak = mix(exp(-gap * gap * 46.0), 0.26, smoothstep(0.12, 0.8, blur));
	float glow = 0.064 + streak * (0.025 + 0.48 * pow(hash(vec2(floor(lamp), 7.0)), 2.0));
	return vec3(0.73, 0.393, 0.172) * glow * fade * shoreward * (1.0 - day * 0.77) * (1.0 - storm);
}

void floe(vec3 eye, out vec3 albedo, out vec3 normal, out float roughness, out vec3 emission, out float rime) {
	vec2 at = spot.xz;
	float away = distance(eye, spot);
	float wide = drift(at * 0.021);
	float edge = away < 320.0 ? mix(drift(at * 0.33 + 11.0), 0.5, smoothstep(240.0, 320.0, away)) : 0.5;
	float snowy = smoothstep(0.42, 0.58, wide * 0.75 + edge * 0.35);
	float blend = smoothstep(0.42, 0.58, wide);
	float detail = 1.0 - smoothstep(140.0, 200.0, away);
	vec3 ice = vec3(0.0);
	vec3 ripple = vec3(0.0);
	float polish = 0.26;
	emission = vec3(0.0);
	if (snowy < 0.999) {
		vec4 floes = away < 260.0 ? broken(ice_albedo, at, 13.0, blend) : texture(ice_albedo, at / 13.0);
		ice = floes.rgb * vec3(0.72, 0.92, 1.12);
		polish = mix(0.12, 0.4, floes.g);
		if (detail > 0.001) {
			ripple = relief(broken(ice_normal, at, 13.0, blend), 0.55);
		}
		emission = reflection(eye.xz, at - eye.xz, edge) * (1.0 - snowy) * (0.2 + edge * 1.32);
	}
	vec3 snow = vec3(0.0);
	vec3 crest = vec3(0.0);
	if (snowy > 0.001) {
		snow = (away < 220.0 ? broken(snow_albedo, at, 4.1, edge).rgb : texture(snow_albedo, at / 4.1).rgb) * vec3(0.74, 0.80, 0.90);
		if (detail > 0.001) {
			crest = relief(broken(snow_normal, at, 4.1, edge), 0.8);
		}
	}
	albedo = mix(ice, snow, snowy);
	roughness = mix(polish, 0.88, snowy);
	rime = frost(at, eye - spot, smoothstep(0.90, 1.0, snowy));
	normal = normalize(vec3(0.0, 1.0, 0.0) + mix(ripple, crest, snowy) * detail);
}

void fragment() {
	float height = spot.y - level;
	float land = step(0.65, height);
	if (height > 0.002 && height < 0.65) {
		land = smoothstep(0.002, 0.16 + 0.49 * drift(spot.xz * 0.13), height);
	}
	vec3 normal = vec3(0.0, 1.0, 0.0);
	vec3 albedo = vec3(0.0);
	float roughness = 0.0;
	vec3 emission = vec3(0.0);
	float rime = 0.0;
	if (land < 1.0) {
		floe(CAMERA_POSITION_WORLD, albedo, normal, roughness, emission, rime);
	}
	if (land > 0.0) {
		vec3 cover;
		vec3 slope;
		float crust;
		float glint;
		snow_surface(normalize(up), COLOR.rgb, CAMERA_POSITION_WORLD, cover, slope, crust, glint);
		albedo = mix(albedo, cover, land);
		normal = mix(normal, slope, land);
		roughness = mix(roughness, crust, land);
		rime = mix(rime, glint, land);
	}
	ALBEDO = albedo;
	EMISSION = emission * (1.0 - land);
	ROUGHNESS = roughness;
	RIM = rime;
	SPECULAR = mix(0.5, 0.35, land) + rime;
	NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
}
