shader_type canvas_item;
render_mode unshaded;

float pulse(float time, float start) {
	return smoothstep(start, start + 0.16, time) * (1.0 - smoothstep(start + 0.16, start + 0.64, time));
}

void fragment() {
	float time = mod(TIME, 5.6);
	float paw_left = step(UV.x, 0.117) * step(UV.y, 0.30);
	float paw_right = step(0.892, UV.x) * step(0.72, UV.y);
	float lettering = 1.0 - max(paw_left, paw_right);
	float sweep_position = mix(-0.32, 1.32, clamp((time - 0.55) / 1.45, 0.0, 1.0));
	float distance_to_sweep = abs(UV.x + (UV.y - 0.5) * 0.19 - sweep_position);
	float glint = (1.0 - smoothstep(0.0, 0.064, distance_to_sweep)) * lettering * 0.38;
	float paw_glow = (paw_left * pulse(time, 2.15) + paw_right * pulse(time, 2.56)) * 0.31;
	float gold = smoothstep(0.23, 0.88, COLOR.r) * smoothstep(0.19, 0.65, COLOR.g);
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0, 0.96, 0.74), (glint + paw_glow) * gold);
}
