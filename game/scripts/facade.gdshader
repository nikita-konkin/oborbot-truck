shader_type spatial;

#include "res://scripts/surface.gdshaderinc"

// The painted sheet places the windows and joints. The wall itself is a
// photographed material at true scale, chosen for each house by its position.
uniform sampler2D sheet_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sheet_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sheet_emission : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D brick_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D brick_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D paints : source_color, filter_nearest, repeat_enable;
uniform float wall_size = 2.4;
uniform float wall_gain = 1.0;
uniform float brick_share = 0.0;
uniform float glow = 1.3;
uniform float storeys = 0.0;
varying flat float run;
varying vec3 spot;
varying vec3 out_way;
varying flat vec3 base;
varying flat vec2 bays;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_way = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	base = MODEL_MATRIX[3].xyz;
	run = abs(NORMAL.x) > 0.5 ? length(MODEL_MATRIX[2].xyz) : length(MODEL_MATRIX[0].xyz);
	bays = vec2(max(1.0, round(run / 12.0)), storeys > 0.0 ? round(length(MODEL_MATRIX[1].xyz) / 3.1) / storeys : 1.0);
}

void fragment() {
	vec2 plan = UV * bays;
	vec3 face = normalize(out_way);
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), face) + vec3(1e-5, 0.0, 0.0));
	vec3 rise = cross(face, side);
	vec3 local = spot - base;
	vec2 at = vec2(dot(local, side), -dot(local, rise));
	float luck = hash(floor(base.xz));
	float brick = step(luck, brick_share);
	vec3 sheet = texture(sheet_albedo, plan).rgb;
	vec3 lit = texture(sheet_emission, plan).rgb;
	float glass = max(smoothstep(0.32, 0.50, (sheet.b - sheet.r) / (sheet.b + 0.01)), smoothstep(0.02, 0.10, max(lit.r, lit.b)));
	vec3 paint = texture(paints, vec2(fract(luck * 7.31), 0.5)).rgb;
	vec3 wall = mix(texture(wall_albedo, at / wall_size).rgb * paint * wall_gain, texture(brick_albedo, at / 1.3).rgb * vec3(1.0, 1.22, 1.42), brick);
	float tone = dot(sheet, vec3(0.33));
	float joint = mix(0.45, 1.0, smoothstep(0.02, 0.11, tone));
	float sill = smoothstep(0.38, 0.50, tone) * (1.0 - glass);
	float soot = mix(0.72, 1.05, drift(vec2(at.x * 0.5, at.y * 0.13) + luck * 50.0));
	float drifted = smoothstep(0.55, 0.15, local.y - 0.6 * drift(at * 0.8));
	vec3 skin = mix(wall * joint * soot, vec3(0.72, 0.78, 0.86), max(sill, drifted));
	vec4 rough_wall = mix(texture(wall_normal, at / wall_size), texture(brick_normal, at / 1.3), brick);
	vec2 bump = (rough_wall.xy * 2.0 - 1.0) * (1.0 - glass) * (1.0 - drifted) * 0.9 + (texture(sheet_normal, plan).xy * 2.0 - 1.0) * 0.6 * (1.0 - glass);
	ALBEDO = mix(skin, sheet * 0.7, glass) * COLOR.rgb;
	IRRADIANCE = vec4(0.14, 0.19, 0.28, 0.42 * (1.0 - glass) * (1.0 - drifted));
	EMISSION = lit * glow * step(0.02, max(lit.r, lit.b));
	ROUGHNESS = mix(0.88, 0.10, glass);
	SPECULAR = mix(0.3, 0.6, glass);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(face + side * bump.x + rise * bump.y), 0.0)).xyz);
}
