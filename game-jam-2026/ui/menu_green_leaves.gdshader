shader_type canvas_item;
render_mode unshaded;

void fragment() {
	float shade = smoothstep(0.08, 0.88, COLOR.g);
	COLOR.rgb = mix(vec3(0.08, 0.20, 0.10), vec3(0.69, 0.88, 0.36), shade);
}
