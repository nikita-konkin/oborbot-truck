shader_type spatial;

#include "res://scripts/surface.gdshaderinc"

uniform sampler2D wall_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D paints : source_color, filter_nearest, repeat_enable;
uniform int finish;
uniform float size;
varying flat vec3 paint;

void vertex() {
	paint = textureLod(paints, vec2(hash(floor(MODEL_MATRIX[3].xz)), 0.5), 0.0).rgb;
}

void fragment() {
	vec3 wall = texture(wall_albedo, UV / size).rgb;
	if (finish == 0) {
		wall *= paint * 3.4;
	} else if (finish == 1) {
		wall = vec3(dot(wall, vec3(0.7))) * vec3(1.1, 1.02, 0.9);
	} else if (finish == 2) {
		wall *= vec3(2.1, 1.68, 1.24);
	} else {
		wall *= 0.8 + 0.2 * cos(UV.y * 42.0);
	}
	ALBEDO = wall * COLOR.rgb;
	EMISSION = ALBEDO * vec3(0.105, 0.094, 0.083);
	NORMAL_MAP = texture(wall_normal, UV / size).rgb;
	ROUGHNESS = 0.86;
}
