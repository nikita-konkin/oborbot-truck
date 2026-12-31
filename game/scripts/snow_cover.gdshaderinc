#include "res://scripts/surface.gdshaderinc"

uniform sampler2D snow_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float bare = 1.0;
uniform bool scaled_drift = false;
varying vec3 spot;
varying vec3 up;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize((scaled_drift ? transpose(inverse(mat3(MODEL_MATRIX))) : MODEL_NORMAL_MATRIX) * NORMAL);
}

void snow_surface(vec3 face, vec3 tint, vec3 eye, out vec3 albedo, out vec3 normal, out float roughness, out float rime) {
	vec2 at = spot.xz;
	float away = distance(eye, spot);
	float patch = drift(at * 0.045);
	float crust = away < 260.0 ? mix(drift(at * 0.31 + 40.0), 0.5, smoothstep(200.0, 260.0, away)) : 0.5;
	vec3 snow = away < 180.0 ? broken(snow_albedo, at, 3.4, patch).rgb : texture(snow_albedo, at / 3.4).rgb;
	albedo = snow * mix(0.80, 1.04, crust) * mix(vec3(0.86, 0.92, 1.0), vec3(1.0, 0.99, 0.97), patch);
	float ground = bare > 0.0 ? smoothstep(0.80, 0.62, face.y + (crust - 0.5) * 0.35) * bare : 0.0;
	if (ground > 0.001) {
		vec3 soil = away < 180.0 ? broken(soil_albedo, at + spot.y, 2.6, crust).rgb : texture(soil_albedo, (at + spot.y) / 2.6).rgb;
		albedo = mix(albedo, soil * 0.55, ground);
	}
	albedo *= tint;
	roughness = mix(0.78, 0.94, crust);
	rime = frost(at, eye - spot, smoothstep(0.80, 0.96, face.y) * smoothstep(0.65, 0.83, tint.b) * (1.0 - ground));
	normal = face;
	if (away < 120.0) {
		vec2 step_size = vec2(0.35, 0.0);
		vec2 dune = vec2(drift((at - step_size.xy) * 0.42) - drift((at + step_size.xy) * 0.42), drift((at - step_size.yx) * 0.42) - drift((at + step_size.yx) * 0.42));
		vec3 bump = relief(broken(snow_normal, at, 3.4, patch), 0.5) + vec3(dune.x, 0.0, dune.y) * 0.55;
		normal = normalize(face + bump * (1.0 - smoothstep(85.0, 120.0, away)));
	}
}

#ifndef COAST
void fragment() {
	vec3 normal;
	snow_surface(normalize(up) * (FRONT_FACING ? 1.0 : -1.0), COLOR.rgb, CAMERA_POSITION_WORLD, ALBEDO, normal, ROUGHNESS, RIM);
	SPECULAR = 0.35 + RIM;
	NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
#ifdef BLENDED
	ALPHA = COLOR.a;
#endif
}
#endif
