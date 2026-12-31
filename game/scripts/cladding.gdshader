shader_type spatial;

uniform sampler2D wall_albedo : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D wall_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D wall_rough : filter_linear_mipmap_anisotropic;
uniform float size;
uniform bool painted;
varying float vertical;

void vertex() {
	UV /= size;
	vertical = 1.0 - abs(normalize(MODEL_NORMAL_MATRIX * NORMAL).y);
}

void fragment() {
	vec3 photo = texture(wall_albedo, UV).rgb;
	vec3 base = painted ? mix(vec3(dot(photo, vec3(0.28, 0.58, 0.14))), photo, 0.28) : photo;
	ALBEDO = min(base * (painted ? vec3(2.5, 2.2, 1.9) : vec3(2.8)) * sqrt(COLOR.rgb), vec3(0.88));
	IRRADIANCE = vec4(0.14, 0.19, 0.28, 0.48 * vertical);
	NORMAL_MAP = texture(wall_normal, UV).rgb;
	ROUGHNESS = texture(wall_rough, UV).r;
}
