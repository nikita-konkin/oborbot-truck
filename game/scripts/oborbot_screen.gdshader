shader_type spatial;
render_mode cull_back;

uniform int emotion_id = 0;
uniform float power_level = 1.0;
uniform vec2 blink_lr = vec2(0.0, 0.0);
uniform vec2 gaze = vec2(0.0, 0.0);
uniform vec2 brow_shift = vec2(0.0, 0.0);
uniform float mouth_open = 0.0;
uniform float mouth_width = 1.0;
uniform float glitch_intensity = 0.0;
uniform float heat_pulse = 0.0;
uniform float emission_energy = 3.4;
uniform float anim_time = 0.0;

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

bool seg_hit(vec2 p, vec2 a, vec2 b, float extra_r) {
	vec2 ab = b - a;
	float denom = max(1.0, dot(ab, ab));
	float t = clamp(dot(p - a, ab) / denom, 0.0, 1.0);
	vec2 d = p - (a + ab * t);
	float rad = 0.58 + extra_r;
	return dot(d, d) < rad * rad;
}

vec3 eval_cell(vec2 cell, float gx_raw) {
	float i = cell.x;
	float j = cell.y;
	bool is_right = i >= 0.0;
	float ax = abs(i + 0.5);
	float blink = clamp(is_right ? blink_lr.y : blink_lr.x, 0.0, 1.0);
	float brow = is_right ? brow_shift.y : brow_shift.x;

	// Local signed gaze so both eyes track the same direction in screen space.
	float gx_eye = i + 0.5 - gaze.x * 2.2;
	float ax_pupil = abs(gx_eye);
	float jy = j - gaze.y * 1.4;

	bool eye_on = false;
	bool accent_on = false;
	bool mouth_on = false;
	vec3 eye_col = vec3(1.0, 0.028, 0.032);
	vec3 mouth_col = vec3(0.38, 0.54, 0.64);
	vec3 accent_col = vec3(1.0, 0.24, 0.02);

	if (emotion_id == 1) {
		// Happy: bouncy ^ ^ chevrons + cheerful smirk.
		float bounce = round(sin(anim_time * 4.2) * 0.7);
		float bj = j + bounce;
		if (blink > 0.65) {
			eye_on = (ax >= 7.0 && ax <= 19.0 && abs(bj + 3.0) < 0.75);
		} else {
			eye_on = seg_hit(vec2(ax, bj), vec2(18.5, -2.0), vec2(13.5, -7.5), 0.95)
				|| seg_hit(vec2(ax, bj), vec2(13.5, -7.5), vec2(7.5, -3.0), 0.95);
		}
		float mw = 8.0 * mouth_width;
		if (mouth_open > 0.18) {
			float mh = 1.4 + mouth_open * 3.0;
			mouth_on = (ax <= mw && j >= 8.0 - mh * 0.3 && j <= 9.5 + mh)
				&& !(ax <= mw - 2.2 && j >= 9.0 && j <= 8.2 + mh);
			if (i >= mw - 1.5 && i <= mw + 3.5 && j >= 5.5 && j <= 8.5) {
				mouth_on = true;
			}
		} else {
			mouth_on = (ax < 8.0 && j >= 9.0 && j <= 10.0)
				|| (i >= 7.0 && i <= 11.0 && j >= 7.0 && j <= 9.0)
				|| (i >= 11.0 && i <= 12.0 && j >= 5.0 && j <= 7.0);
		}
		eye_col = vec3(1.0, 0.045, 0.035);
		mouth_col = vec3(0.46, 0.64, 0.74);
	} else if (emotion_id == 4) {
		// Alert: wide startled eyes + raised brows + tense O-mouth.
		float ej = j + 1.0;
		bool brow_line = seg_hit(vec2(ax, ej + brow), vec2(21.5, -10.5), vec2(13.0, -11.8), 0.25)
			|| seg_hit(vec2(ax, ej + brow), vec2(13.0, -11.8), vec2(5.5, -9.8), 0.25);
		vec2 ep = vec2((ax - 12.5) / 6.2, (ej + 2.5) / 4.8);
		float ed = dot(ep, ep);
		bool ring = ed < 1.12 && ed > 0.42;
		vec2 pp = vec2((ax_pupil - 12.5) / 2.2, (jy + 1.5) / 2.1);
		bool pupil = dot(pp, pp) < 1.0;
		eye_on = brow_line || ring || pupil;
		float rad_x = 5.5 + mouth_open * 3.8;
		float rad_y = 2.6 + mouth_open * 2.2;
		vec2 mp = vec2(ax / rad_x, (j - 9.8) / rad_y);
		float md = dot(mp, mp);
		mouth_on = md < 1.18 && md > 0.34;
		eye_col = vec3(1.0, 0.06, 0.015);
		mouth_col = vec3(1.0, 0.26, 0.03);
	} else if (emotion_id == 5) {
		// Smug: cocked skeptical right brow, half-lidded left eye, crooked smirk.
		float brow_y = is_right ? (-10.2 + brow) : (-5.8 + brow);
		bool brow_line = is_right
			? seg_hit(vec2(ax, j), vec2(21.5, brow_y + 1.5), vec2(12.5, brow_y - 1.2), 0.35)
				|| seg_hit(vec2(ax, j), vec2(12.5, brow_y - 1.2), vec2(5.5, brow_y + 1.0), 0.35)
			: seg_hit(vec2(ax, j), vec2(21.0, brow_y), vec2(5.5, brow_y + 0.5), 0.45);
		bool lower = seg_hit(vec2(ax, j), vec2(18.0, 0.0), vec2(6.5, 0.5), 0.32);
		vec2 pp = vec2((ax_pupil - 11.5) / 2.4, (jy + 2.5) / 1.65);
		bool pupil = dot(pp, pp) < 1.0 && j >= brow_y + 1.5 && j <= -0.8;
		eye_on = brow_line || lower || pupil;
		float talk_h = mouth_open * 2.5;
		bool smirk_line = (i >= -7.0 && i <= 6.0 && abs(j - (9.5 - i * 0.12)) < (0.85 + talk_h * 0.45))
			|| (i > 6.0 && i <= 12.0 && abs(j - (8.8 - (i - 6.0) * 0.52)) < 0.95);
		mouth_on = smirk_line;
		eye_col = vec3(1.0, 0.035, 0.032);
		mouth_col = vec3(0.42, 0.60, 0.72);
	} else if (emotion_id == 6) {
		// Sleepy / Quiet: heavy horizontal half-lids + flat mouth.
		bool lid = ax >= 4.5 && ax <= 20.0 && j >= -4.5 && j <= -3.0;
		bool slit = ax >= 6.5 && ax <= 17.5 && j > -3.0 && j <= -1.0 && abs(ax_pupil - 11.5) < 3.6;
		eye_on = lid || slit;
		float mh = mouth_open * 1.6;
		mouth_on = ax <= 7.5 && abs(j - 9.0) <= (0.65 + mh);
		eye_col = vec3(0.75, 0.035, 0.028);
		mouth_col = vec3(0.28, 0.38, 0.48);
	} else if (emotion_id == 7) {
		// Focused / Autopilot: sharp visor eyes + scanning glint + corner telemetry ticks.
		bool top_edge = seg_hit(vec2(ax, j + brow), vec2(21.5, -6.5), vec2(5.5, -4.5), 0.45);
		bool bot_edge = seg_hit(vec2(ax, j), vec2(19.5, -0.5), vec2(6.5, -0.5), 0.35);
		bool pupil = abs(ax_pupil - 12.5) < 2.8 && j >= -4.2 && j <= -1.2;
		eye_on = top_edge || bot_edge || pupil;
		float mh = mouth_open * 2.2;
		mouth_on = (ax <= 8.5 * mouth_width && abs(j - 9.0) <= (0.8 + mh * 0.5))
			&& !(mouth_open > 0.35 && ax <= 5.5 && abs(j - 9.0) < mh * 0.35);
		// Telemetry ticks in bottom corners.
		float phase = fract(anim_time * 1.4);
		bool bar_l = i >= -24.0 && i <= -16.0 && j >= 15.0 && j <= 16.0 && ((i + 24.0) / 8.0 < (0.35 + 0.6 * abs(sin(anim_time * 2.3))));
		bool bar_r = i >= 16.0 && i <= 24.0 && j >= 15.0 && j <= 16.0 && ((24.0 - i) / 8.0 < (0.35 + 0.6 * abs(cos(anim_time * 2.1 + phase))));
		accent_on = bar_l || bar_r;
		eye_col = vec3(1.0, 0.04, 0.032);
		mouth_col = vec3(0.36, 0.56, 0.66);
		accent_col = vec3(0.06, 0.78, 0.54);
	} else {
		// Emotion 0 (online), 2 (overheat), 3 (glitch_q4): iconic Oborbot angry face.
		float bj = j + brow;
		bool brow_ridge = seg_hit(vec2(ax, bj), vec2(22.5, -9.0), vec2(16.5, -7.0), 0.0)
			|| seg_hit(vec2(ax, bj), vec2(16.5, -7.0), vec2(10.5, -4.0), 0.0)
			|| seg_hit(vec2(ax, bj), vec2(10.5, -4.0), vec2(5.5, -3.0), 0.0);
		bool socket = seg_hit(vec2(ax, j), vec2(17.5, -7.0), vec2(16.5, -1.0), 1.3)
			|| seg_hit(vec2(ax, j), vec2(16.5, -1.0), vec2(14.5, 1.0), 1.0)
			|| seg_hit(vec2(ax, j), vec2(14.5, 1.0), vec2(6.5, 1.0), 0.24)
			|| seg_hit(vec2(ax, j), vec2(6.5, 1.0), vec2(2.5, -3.0), 0.13)
			|| seg_hit(vec2(ax, j), vec2(2.5, -3.0), vec2(4.5, -7.0), 0.0);
		bool flare = seg_hit(vec2(ax, j), vec2(20.5, 0.0), vec2(18.5, 1.0), 0.5)
			|| seg_hit(vec2(ax, j), vec2(20.5, 3.0), vec2(17.5, 3.0), 0.0);
		vec2 pp = vec2((ax_pupil - 10.2) / 2.65, (jy + 3.0) / 1.75);
		bool pupil = dot(pp, pp) < 1.0;
		eye_on = brow_ridge || socket || flare || pupil;

		if (emotion_id == 2) {
			// Overheat: filled hot eyes + roaring rectangular red mouth + corner thermal sparks.
			eye_on = eye_on || (ax > 4.0 && ax < 19.0 && j <= 0.0 && j > -4.0);
			float mw = 10.5 * mix(0.95, 1.15, mouth_open);
			float top_y = 6.8 - mouth_open * 0.9;
			float bot_y = 13.0 + mouth_open * 1.1;
			mouth_on = seg_hit(vec2(ax, j), vec2(0.5, top_y), vec2(mw, top_y), 0.5)
				|| seg_hit(vec2(ax, j), vec2(0.5, bot_y), vec2(mw, bot_y), 0.5)
				|| seg_hit(vec2(ax, j), vec2(mw, top_y), vec2(mw, bot_y), 0.5);
			// Pulsing inner core bars when speaking or overheating.
			if (ax < mw - 2.0 && j > top_y + 1.5 && j < bot_y - 1.5) {
				float bar_wave = sin(ax * 0.85 + anim_time * 12.0) * 0.5 + 0.5;
				if (bar_wave < (0.25 + mouth_open * 0.55 + heat_pulse * 0.25) && mod(j, 2.0) < 1.0) {
					accent_on = true;
				}
			}
			// Rising heat sparks in upper corners.
			if (ax > 18.0 && j < -11.0 && j > -19.0) {
				float spark_y = floor(mod(-j + anim_time * 7.0 + floor(ax) * 1.7, 8.0));
				if (spark_y < 1.0 && hash21(vec2(floor(ax), floor(anim_time * 4.0))) > 0.62) {
					accent_on = true;
				}
			}
			eye_col = mix(vec3(1.0, 0.032, 0.015), vec3(1.0, 0.14, 0.015), heat_pulse * 0.5);
			mouth_col = vec3(1.0, 0.05, 0.008);
			accent_col = vec3(1.0, 0.34, 0.025);
		} else {
			// Online or Q4 downturned frown that opens cleanly when talking.
			float talk = mouth_open;
			if (talk > 0.12) {
				float mw = (8.5 + talk * 2.5) * mouth_width;
				float top_y = 6.8 - talk * 0.6;
				float bot_y = 9.8 + talk * 3.2;
				bool outer = (ax <= mw && j >= top_y && j <= bot_y)
					|| (ax >= mw - 1.5 && ax <= mw + 2.0 && j >= top_y + 2.0 && j <= bot_y + 1.0);
				bool inner = (ax <= mw - 2.4 && j >= top_y + 2.0 && j <= bot_y - 1.6);
				mouth_on = outer && !inner;
			} else {
				mouth_on = (ax <= 8.0 && j >= 7.0 && j <= 9.0)
					|| (ax >= 7.0 && ax <= 11.0 && j >= 9.0 && j <= 12.0)
					|| (ax >= 7.0 && ax <= 9.0 && j == 8.0);
			}
			if (emotion_id == 3) {
				eye_col = vec3(0.025, 0.66, 0.92);
				mouth_col = vec3(0.32, 0.62, 0.76);
				// Subtle phantom interference pixels during Q4 glitch.
				float tick = floor(anim_time * 14.0);
				if (hash21(vec2(i, j) + tick * 0.37) > (0.9965 - glitch_intensity * 0.008)) {
					accent_on = true;
					accent_col = hash21(vec2(j, tick)) > 0.5 ? vec3(1.0, 0.04, 0.06) : vec3(0.05, 0.80, 1.0);
				}
			}
		}
	}

	// Apply smooth LED eyelid blink across eye region (except happy which already handled wink/blink).
	if (emotion_id != 1 && blink > 0.02 && j < 4.5 && j > -12.5) {
		float top_lid = mix(-11.0, -3.2, blink);
		float bot_lid = mix(4.0, -2.2, blink);
		if (j < top_lid || j > bot_lid) {
			eye_on = false;
		}
		if (blink > 0.72 && ax >= 5.0 && ax <= 18.5 && abs(j + 2.8) < 0.7) {
			eye_on = true;
		}
	}

	// Q4 random dropout of individual LEDs.
	if (emotion_id == 3 && glitch_intensity > 0.1) {
		float tick = floor(anim_time * 11.0);
		if (hash21(vec2(i + 13.0, j * 3.0 + tick)) < glitch_intensity * 0.14) {
			eye_on = false;
		}
	}

	vec3 col = vec3(0.0);
	if (eye_on) {
		col = eye_col;
	}
	if (mouth_on) {
		col = mouth_col;
	}
	if (accent_on) {
		col = max(col, accent_col);
	}
	return col;
}

void fragment() {
	vec3 glass_base = vec3(0.003, 0.006, 0.009);
	ALBEDO = glass_base;
	METALLIC = 0.19;
	ROUGHNESS = 0.14;

	float pwr = clamp(power_level, 0.0, 1.0);
	if (pwr <= 0.002) {
		EMISSION = vec3(0.0);
	} else {
		// CRT power-on warm-up / power-off collapse transform.
		vec2 uv = UV;
		float line_flash = 0.0;
		if (pwr < 0.999) {
			float v_scale = smoothstep(0.32, 1.0, pwr);
			float h_scale = smoothstep(0.02, 0.42, pwr);
			vec2 centered = uv - vec2(0.5);
			centered.y /= max(0.025, v_scale);
			centered.x /= max(0.03, h_scale);
			uv = centered + vec2(0.5);
			float dot_band = exp(-pow((UV.y - 0.5) / max(0.012, v_scale * 0.08), 2.0))
				* exp(-pow((UV.x - 0.5) / max(0.02, h_scale * 0.55), 2.0));
			line_flash = dot_band * (1.0 - pwr) * 2.2;
		}

		bool inside = uv.x >= 0.0 && uv.x <= 1.0 && uv.y >= 0.0 && uv.y <= 1.0;
		vec3 emit = vec3(0.0);
		if (inside) {
			float gx = uv.x * 56.0 - 28.0;
			float gy = uv.y * 42.0 - 21.0;

			// Q4 dynamic horizontal slice tearing.
			if (glitch_intensity > 0.02) {
				float band = floor(gy * 0.5);
				float t_step = floor(anim_time * 9.0);
				float r = hash21(vec2(band, t_step));
				if (r > (0.86 - glitch_intensity * 0.28)) {
					gx += (hash21(vec2(band + 5.0, t_step)) - 0.5) * 6.5 * glitch_intensity;
				}
				if (mod(floor(gy * 0.5), 3.0) == 0.0 && emotion_id == 3) {
					gx += 1.6 * glitch_intensity;
				}
			}

			vec2 cell = floor(vec2(gx, gy));
			vec3 core = eval_cell(cell, gx);

			// Unlit dark moat around each phosphor LED cell.
			vec2 f = abs(fract(vec2(gx, gy)) - vec2(0.5));
			float moat = clamp((0.418 - max(f.x, f.y)) * 22.0, 0.0, 1.0);

			// Soft internal CRT phosphor scatter from neighbors.
			vec3 halo = eval_cell(cell + vec2(1.0, 0.0), gx)
				+ eval_cell(cell + vec2(-1.0, 0.0), gx)
				+ eval_cell(cell + vec2(0.0, 1.0), gx)
				+ eval_cell(cell + vec2(0.0, -1.0), gx);
			halo *= 0.25;

			vec3 phosphor = core * moat + halo * 0.16 + core * 0.08;

			// Subtle CRT scanlines and slow vertical hum bar.
			float scan = 0.90 + 0.10 * sin(uv.y * 42.0 * 6.2831853);
			float hum = 0.96 + 0.04 * sin(uv.y * 9.0 - anim_time * 2.4);
			// Subtle dark-glass edge vignette.
			vec2 vpos = (uv - vec2(0.5)) * 2.0;
			float vig = clamp(1.0 - 0.16 * dot(vpos, vpos), 0.72, 1.0);
			// Gentle dark-CRT ambient phosphor base glow.
			vec3 screen_tint = emotion_id == 3 ? vec3(0.0008, 0.0032, 0.0044) : (emotion_id == 2 ? vec3(0.0042, 0.0008, 0.0003) : vec3(0.0010, 0.0016, 0.0022));
			emit = (phosphor * scan * hum + screen_tint) * vig;
		}
		emit += vec3(0.95, 0.92, 0.88) * line_flash;
		EMISSION = emit * emission_energy * smoothstep(0.0, 0.15, pwr);
	}
}
