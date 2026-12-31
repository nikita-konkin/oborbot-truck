#include "res://scripts/surface.gdshaderinc"

uniform sampler2D layout_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bed_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bed_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bed_rough : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float bed_gain = 0.34;
uniform float glaze = 1.0;
varying vec3 spot;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 at = spot.xz;
	float away = -VERTEX.z;
	vec3 plan = texture(layout_map, UV).rgb;
	float wide = drift(at * 0.09);
	float fine = away < 180.0 ? mix(drift(at * 1.3 + 9.0), 0.5, smoothstep(130.0, 180.0, away)) : 0.5;
	float mark_mask = smoothstep(0.03, 0.08, plan.r - plan.b);
	float mark = mark_mask * smoothstep(0.30, 0.55, fine);
	float white = dot(plan, vec3(0.3, 0.5, 0.2)) * (1.0 - mark_mask);
	float lane = abs(abs(abs(UV.x - 0.5) - 0.25) - 0.085);
	float worn = away < 160.0 ? mix(drift(vec2(UV.x * 46.0, UV.y * 5.0)), 0.5, smoothstep(110.0, 160.0, away)) : 0.5;
	float track = smoothstep(0.075, 0.02, lane + (worn - 0.5) * 0.05);
	float snowy = smoothstep(0.10, 0.30, white * mix(1.35, 0.25, track) + (fine - 0.5) * 0.16 + (worn - 0.5) * 0.26 + (wide - 0.5) * 0.16);
	float detail = 1.0 - smoothstep(85.0, 120.0, away);
	vec3 bed_col = vec3(0.0);
	vec3 bed_bump = vec3(0.0);
	float bed_r = 0.75;
	if (snowy < 0.999) {
		vec3 grain = (away < 160.0 ? broken(bed_albedo, at, 2.8, wide).rgb : texture(bed_albedo, at / 2.8).rgb);
		float slush_t = smoothstep(0.35, 0.75, wide) * 0.55;
		vec3 bed = grain * bed_gain;
		if (slush_t > 0.001) {
			vec3 slush = (away < 160.0 ? broken(soil_albedo, at, 3.1, fine).rgb : texture(soil_albedo, at / 3.1).rgb) * 0.30;
			bed = mix(bed, slush, slush_t);
		}
		bed = mix(bed, vec3(0.42, 0.40, 0.33), mark * 0.8);
		float wet = (glaze > 0.0 && away < 220.0) ? smoothstep(0.52, 0.72, drift(at * 0.21 + 70.0)) * (1.0 - snowy) * glaze : 0.0;
		bed_col = bed * mix(1.0, 0.6, wet);
		if (detail > 0.001) {
			bed_bump = relief(broken(bed_normal, at, 2.8, wide), 0.75) * (1.0 - wet * 0.85);
			bed_r = mix(0.55 + 0.4 * broken(bed_rough, at, 2.8, wide).r, 0.16, wet);
		} else {
			bed_r = mix(0.75, 0.16, wet);
		}
	}
	vec3 snow_col = vec3(0.0);
	vec3 snow_bump = vec3(0.0);
	if (snowy > 0.001) {
		vec3 snow_tex = away < 160.0 ? broken(snow_albedo, at, 2.6, wide).rgb : texture(snow_albedo, at / 2.6).rgb;
		snow_col = snow_tex * mix(vec3(0.46, 0.41, 0.36), vec3(0.80, 0.84, 0.90), smoothstep(0.45, 0.95, snowy * 0.75 + fine * 0.45 - track * 0.25));
		if (detail > 0.001) {
			snow_bump = relief(broken(snow_normal, at, 2.6, wide), 1.0);
		}
	}
	vec3 bump = mix(bed_bump, snow_bump, snowy) * detail;
	ALBEDO = mix(bed_col, snow_col, snowy) * COLOR.rgb;
	ROUGHNESS = mix(bed_r, 0.88, snowy);
	SPECULAR = 0.45;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(0.0, 1.0, 0.0) + bump), 0.0)).xyz);
#ifdef BLENDED
	ALPHA = COLOR.a;
#endif
}
