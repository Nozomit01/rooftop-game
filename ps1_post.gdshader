shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, filter_nearest, repeat_disable;
uniform float color_levels : hint_range(6.0, 32.0, 1.0) = 12.0;
uniform float dither_strength : hint_range(0.0, 3.0, 0.01) = 1.45;
uniform float grain_strength : hint_range(0.0, 0.18, 0.001) = 0.075;
uniform float grain_speed : hint_range(0.0, 30.0, 0.1) = 14.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float bayer4(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));

	if (y == 0) {
		if (x == 0) { return 0.03125; }
		if (x == 1) { return 0.53125; }
		if (x == 2) { return 0.15625; }
		return 0.65625;
	}
	if (y == 1) {
		if (x == 0) { return 0.78125; }
		if (x == 1) { return 0.28125; }
		if (x == 2) { return 0.90625; }
		return 0.40625;
	}
	if (y == 2) {
		if (x == 0) { return 0.21875; }
		if (x == 1) { return 0.71875; }
		if (x == 2) { return 0.09375; }
		return 0.59375;
	}

	if (x == 0) { return 0.96875; }
	if (x == 1) { return 0.46875; }
	if (x == 2) { return 0.84375; }
	return 0.34375;
}

void fragment() {
	vec3 color = texture(screen_texture, SCREEN_UV).rgb;
	vec2 pixel = floor(FRAGCOORD.xy);

	float dither = bayer4(pixel) - 0.5;
	color += vec3(dither * (dither_strength / color_levels));
	color = floor(color * color_levels + 0.5) / color_levels;

	float frame = floor(TIME * grain_speed);
	float grain = hash21(pixel + vec2(frame * 37.0, frame * 17.0)) - 0.5;
	color += vec3(grain * grain_strength);

	COLOR = vec4(clamp(color, vec3(0.0), vec3(1.0)), 1.0);
}
