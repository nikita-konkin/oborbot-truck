shader_type spatial;

uniform sampler2D finish : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 paint : source_color;
uniform float metallic = 0.24;
uniform float roughness = 0.38;
uniform float grain = 0.2;
uniform float flake = 0.0;
uniform float pearl = 0.0;
uniform float coat = 0.0;

varying vec3 spot;

float speck(vec3 cell) {
	return fract(sin(dot(floor(cell), vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void vertex() {
	spot = VERTEX;
}

void fragment() {
	vec3 original = texture(finish, UV).rgb;
	float shade = dot(original, vec3(0.30, 0.59, 0.11));
	float mean = dot(textureLod(finish, vec2(0.5), 16.0).rgb, vec3(0.30, 0.59, 0.11));
	float wear = clamp(shade / max(mean, 0.04), 0.45, 1.6);
	vec3 base = paint * (0.12 + 0.76 * wear) + vec3(0.02 * wear);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 sheen = mix(vec3(0.95, 0.55, 0.85), vec3(0.35, 0.85, 0.95), smoothstep(0.35, 0.90, facing));
	base = mix(base, base * 0.6 + sheen * 0.40 * wear, pearl * (0.08 + 0.75 * (1.0 - facing)));
	vec3 cell = spot * 90.0;
	float glint = (speck(cell) - 0.5) * flake * clamp(1.4 - length(fwidth(cell)) * 0.7, 0.25, 1.0);
	ALBEDO = base * (1.0 + glint * 1.4);
	ROUGHNESS = clamp(roughness + grain * shade - glint * 0.5, 0.05, 1.0);
	METALLIC = metallic;
	CLEARCOAT = coat;
	CLEARCOAT_ROUGHNESS = 0.12;
}
