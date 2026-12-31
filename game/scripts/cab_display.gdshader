shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 ink : source_color;
uniform bool electric;
uniform bool compact;
uniform bool tablet;
uniform bool arc;
uniform bool trike;
uniform bool fh;
uniform bool courier;
instance uniform bool battery_page = false;
uniform vec4 data; // km/h, fuel or battery %, gear glyph, indicator bits

// Symbols occupy two rows under the dials. Coordinates are local to the screen.
float glyph(vec2 uv, int index, vec2 center, vec2 size) {
	vec2 p = (uv - center) / size;
	vec2 tile = vec2(float(index % 12), float(index / 12));
	vec2 scale = vec2(0.0625, 0.25);
	vec2 pos = vec2(0.25, 0.5) + (tile + vec2(0.5) + p * vec2(1.0, 0.625)) * scale;
	float mask = textureGrad(atlas, pos, dFdx(pos), dFdy(pos)).r;
	return max(abs(p.x), abs(p.y)) < 0.5 ? mask : 0.0;
}

float number(vec2 uv, int value, vec2 center, vec2 size) {
	vec2 step_x = vec2(size.x, 0.0);
	vec2 right = center + step_x * (value >= 100 ? 1.0 : (value >= 10 ? 0.5 : 0.0));
	float digits = glyph(uv, value % 10, right, size);
	if (value >= 10) {
		digits += glyph(uv, (value / 10) % 10, right - step_x, size);
	}
	if (value >= 100) {
		digits += glyph(uv, value / 100, right - step_x * 2.0, size);
	}
	return digits;
}

// Radians run clockwise from the top of the dial. UV is aspect corrected
// by the caller so the Ford's charge ring stays round on its wider screen.
float sweep(vec2 p, float radius, float width, float end_angle, float progress) {
	float phase = atan(p.x, -p.y + 0.00001);
	float track = (phase + end_angle) / (2.0 * end_angle);
	float band = 1.0 - smoothstep(width, width + 0.011, abs(length(p) - radius));
	return abs(phase) > end_angle ? 0.0 : band * (track <= progress ? 1.0 : 0.13);
}

vec3 indicators(vec2 uv, vec2 pos, vec2 spacing, vec2 size, int flags) {
	return vec3(0.08, 1.1, 0.43) * ((flags & 1) != 0 ? 1.0 : 0.06) * glyph(uv, 16, pos, size)
		+ vec3(1.4, 0.045, 0.01) * ((flags & 2) != 0 ? 1.0 : 0.06) * glyph(uv, 15, pos + spacing, size);
}

void fragment() {
	int flags = int(data.w);
	vec3 amber = vec3(1.0, 0.45, 0.05);
	vec3 red = vec3(1.4, 0.045, 0.01);
	vec3 level = data.y <= 5.0 ? red : ink;
	vec3 white = vec3(0.88, 0.94, 1.0);
	vec3 blue = vec3(0.035, 0.43, 1.0);
	vec3 charge = data.y <= 5.0 ? red : vec3(0.16, 0.93, 0.49);
	vec3 color = vec3(0.004, 0.011, 0.013) + vec3(0.014, 0.022, 0.024) * pow(1.0 - UV.y, 3.0);
	if (battery_page) {
		// Charge overview shown on a navigation screen before a navigator connects.
		vec2 p = (UV - vec2(0.305, 0.47)) * vec2(1.91, 1.0);
		color = vec3(0.006, 0.021, 0.065) + blue * 0.07 * (1.0 - UV.y);
		color += (data.y <= 5.0 ? red : blue) * sweep(p, 0.34, 0.035, 2.62, data.y / 100.0);
		color += level * glyph(UV, 18, vec2(0.305,0.46), vec2(0.18,0.45));
		color += level * number(UV, int(data.y), vec2(0.666,0.452), vec2(0.115,0.38));
		color += level * glyph(UV, 13, vec2(0.89,0.47), vec2(0.092,0.31));
	} else if (fh) {
		// Central speed dial. Put gear and charge below the upper wheel rim.
		vec2 p = (UV - vec2(0.5, 0.535)) * vec2(2.65, 1.0);
		color = vec3(0.003,0.009,0.022) + blue * 0.095 * exp(-5.0 * dot(p,p));
		color += blue * sweep(p,0.415,0.026,2.32,data.x/120.0);
		color += ink * sweep(p,0.465,0.009,2.32,1.0);
		color += white * number(UV,int(data.x),vec2(0.5,0.445),vec2(0.08,0.36));
		color += ink * glyph(UV,14,vec2(0.50,0.714),vec2(0.13,0.36));
		color += amber * glyph(UV,int(data.z),vec2(0.24,0.46),vec2(0.096,0.33));
		color += indicators(UV,vec2(0.18,0.745),vec2(0.105,0),vec2(0.087,0.29),flags);
		color += level * number(UV,int(data.y),vec2(0.762,0.50),vec2(0.061,0.27));
		color += level * glyph(UV,13,vec2(0.881,0.50),vec2(0.058,0.25));
		color += charge * glyph(UV,18,vec2(0.717,0.752),vec2(0.084,0.30));
		if (UV.x > 0.78 && UV.x < 0.936 && abs(UV.y-0.75) < 0.035) {
			color += charge * (UV.x < 0.78 + 0.156*data.y/100.0 ? 1.0 : 0.10);
		}
	} else if (tablet) {
		// Semi left tablet. Speed and drive state above the energy strip.
		color = vec3(0.012,0.018,0.028);
		if (UV.y > 0.67) { color = vec3(0.026,0.039,0.060); }
		color += white * number(UV,int(data.x),vec2(0.28,0.34),vec2(0.146,0.49));
		color += ink * glyph(UV,14,vec2(0.541,0.48),vec2(0.139,0.36));
		color += white * glyph(UV,int(data.z),vec2(0.794,0.23),vec2(0.105,0.27));
		color += indicators(UV,vec2(0.725,0.49),vec2(0.136,0),vec2(0.103,0.255),flags);
		color += charge * glyph(UV,18,vec2(0.113,0.839),vec2(0.109,0.276));
		color += level * number(UV,int(data.y),vec2(0.620,0.825),vec2(0.073,0.213));
		color += level * glyph(UV,13,vec2(0.754,0.825),vec2(0.072,0.19));
		if (UV.x > 0.20 && UV.x < 0.472 && abs(UV.y-0.84) < 0.032) {
			color += charge * (UV.x < 0.20 + 0.272*data.y/100.0 ? 1.0 : 0.13);
		}
	} else if (courier) {
		// WORK has a compact backlit LCD with dark digits.
		vec3 lcd = vec3(0.35,0.56,0.36);
		float mask = number(UV,int(data.x),vec2(0.278,0.43),vec2(0.148,0.5));
		mask += glyph(UV,14,vec2(0.278,0.729),vec2(0.182,0.41));
		mask += glyph(UV,int(data.z),vec2(0.65,0.28),vec2(0.126,0.31));
		mask += glyph(UV,18,vec2(0.84,0.28),vec2(0.135,0.33));
		mask += number(UV,int(data.y),vec2(0.703,0.62),vec2(0.088,0.273));
		mask += glyph(UV,13,vec2(0.88,0.62),vec2(0.088,0.24));
		if ((flags & 1) != 0) { mask += glyph(UV,16,vec2(0.1,0.15),vec2(0.101,0.225)); }
		if ((flags & 2) != 0) { mask += glyph(UV,15,vec2(0.427,0.15),vec2(0.101,0.225)); }
		if (abs(UV.x-0.515) < 0.006 && abs(UV.y-0.44) < 0.32) { mask = 0.66; }
		color = mix(lcd,vec3(0.008,0.024,0.013),clamp(mask,0.0,1.0));
		if (data.y <= 5.0 && UV.x > 0.55 && UV.y > 0.45) { color *= vec3(2.0,0.39,0.1); }
	} else if (trike) {
		color += indicators(UV,vec2(0.475,0.266),vec2(0.106,0),vec2(0.097,0.25),flags);
		color += ink * number(UV, int(data.x), vec2(0.285,0.46), vec2(0.17,0.59));
		color += amber * glyph(UV, 14, vec2(0.532,0.585), vec2(0.155,0.48));
		color += level * glyph(UV, 18, vec2(0.75,0.29), vec2(0.22,0.44));
		color += level * number(UV, int(data.y), vec2(0.74,0.65), vec2(0.082,0.29));
		color += level * glyph(UV, 13, vec2(0.91,0.65), vec2(0.085,0.29));
	} else if (compact) {
		// Square display between the two K5 gauges.
		color += ink * number(UV, int(data.x), vec2(0.50, 0.36), vec2(0.26, 0.43));
		color += ink * glyph(UV, 14, vec2(0.50, 0.68), vec2(0.36, 0.38));
	} else {
		if (arc) {
			vec2 p = (UV - vec2(0.24, 0.485)) * vec2(2.25, 1.0);
			color += ink * sweep(p,0.403,0.023,2.22,data.x/140.0);
			color += ink * number(UV, int(data.x), vec2(0.24, 0.415), vec2(0.089,0.38));
		} else {
			color += ink * number(UV, int(data.x), vec2(0.245, 0.39), vec2(0.145, 0.53));
		}
		color += ink * glyph(UV, 14, vec2(0.53, 0.65), vec2(0.135, 0.45));
		color += amber * glyph(UV, int(data.z), vec2(0.53, 0.28), vec2(0.095, 0.32));
		color += level * number(UV, int(data.y), vec2(0.772, 0.30), vec2(0.073, 0.32));
		color += level * glyph(UV, 13, vec2(0.92, 0.30), vec2(0.08, 0.32));
		color += level * glyph(UV, electric ? 18 : 17, vec2(0.90, 0.63), vec2(0.10, 0.35));
		color += indicators(UV,vec2(0.675,0.63),vec2(0.115,0),vec2(0.10,0.35),flags);
	}
	float bar = (UV.x - 0.06) / 0.88 * 20.0;
	if ((!tablet && !fh || battery_page) && bar >= 0.0 && bar < 20.0 && fract(bar) < 0.82 && abs(UV.y - 0.87) < 0.048) {
		bool filled = floor(bar) * 5.0 < data.y;
		if (courier) {
			color *= filled ? 0.07 : 0.78;
		} else {
			color += level * (filled ? 0.95 : 0.085);
		}
	}
	ALBEDO = color;
}
