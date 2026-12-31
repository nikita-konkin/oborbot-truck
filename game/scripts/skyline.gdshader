shader_type spatial;
render_mode unshaded, fog_disabled;

#include "res://scripts/surface.gdshaderinc"

uniform sampler2D windows : filter_linear_mipmap, repeat_enable;
uniform float origin;
uniform float day;
uniform float storm;
varying vec2 bays;
varying vec3 point;
varying flat float district;
varying float face;

void vertex() {
	vec3 normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (COLOR.a > 0.9) {
		float width = max(0.0, distance(point, CAMERA_POSITION_WORLD) * 0.00042 - 0.32);
		VERTEX += NORMAL * min(width, 1.2);
	}
	bays = vec2(UV.x / 4.9, point.y / 4.7);
	district = hash(floor(MODEL_MATRIX[3].xz));
	face = 0.54 + 0.31 * normal.x + 0.22 * normal.z;
}

void fragment() {
	vec3 tint = COLOR.rgb * COLOR.rgb;
	float base = exp(-max(0.0, point.y) * 0.014);
	float lights = 1.0 - 0.75 * day;
	vec3 wall = tint * (0.5 + face + 0.52 * day);
	vec3 lamp = vec3(0.0);
	if (COLOR.a > 0.9) {
		wall = tint * lights;
	} else if (COLOR.a > 0.5) {
		float room = hash(floor(vec2(point.z / 2.75, point.y / 3.6)));
		lamp = vec3(1.0, 0.6, 0.27) * step(0.38, room) * (0.3 + 0.7 * room);
	} else if (COLOR.a > 0.2) {
		wall = mix(vec3(0.013, 0.02, 0.034), vec3(0.052, 0.068, 0.095), district) * (0.5 + face + 0.52 * day);
		lamp = texture(windows, (bays + district * 57.0) / 64.0).rgb;
	}
	wall += lamp * (0.45 + base * 0.58) * lights;
	wall += vec3(0.086, 0.041, 0.017) * base * lights * (0.45 + district);
	float depth = smoothstep(1450.0, 5300.0, length(CAMERA_POSITION_WORLD - point));
	float fog = 0.076 + 0.13 * depth + 0.17 * smoothstep(-50.0, 730.0, point.x - origin);
	vec3 mist = vec3(0.061, 0.081, 0.114) * (1.0 + 0.25 * day) * exp(-max(0.0, point.y) / 1990.0);
	ALBEDO = mix(mix(wall, vec3(0.157, 0.195, 0.247), fog), mist, storm * 0.94);
}
