shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;

// The first few metres of a beam are too narrow for the world's fog grid.
// Approximate the light scattered there by the distance from the view ray
// to the lamp axis. The spotlight itself lights the road and casts shadows.
uniform float reach;
uniform vec3 tint : source_color;
varying vec3 lamp;
varying vec3 axis;

void vertex() {
	lamp = (MODELVIEW_MATRIX * vec4(0.0, -0.5 * reach, 0.0, 1.0)).xyz;
	axis = normalize(MODELVIEW_MATRIX[1].xyz);
}

void fragment() {
	vec3 projected = axis - VIEW * dot(VIEW, axis);
	float along = clamp(-dot(lamp, projected) / max(0.0001, dot(projected, projected)), 0.0, reach);
	float radius = 0.10 + 0.32 * along;
	float radial = length(cross(VIEW, lamp + axis * along)) / radius;
	float weight = 1.0 - smoothstep(0.0, 1.0, radial);
	float falloff = (1.0 - smoothstep(0.0, reach, along)) / (1.0 + 1.6 * along);
	ALBEDO = tint * 0.24 * weight * weight * falloff;
}
