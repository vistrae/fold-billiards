shader_type canvas_item;
// Stylized 3D pixel-art post-process with square pixel snapping, 4x4 Bayer dithering,
// and gentle palette quantization. Lives on a CanvasLayer below HUD so UI stays razor-sharp.

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform float pixel_size : hint_range(1.0, 8.0) = 2.2;
uniform float color_levels : hint_range(6.0, 48.0) = 24.0;
uniform float dither_strength : hint_range(0.0, 1.0) = 0.16;
uniform float saturation_boost : hint_range(0.8, 1.5) = 1.12;
uniform bool enabled = true;

float bayer4x4(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int idx = x + y * 4;
	float m[16] = float[](
		 0.0,  8.0,  2.0, 10.0,
		12.0,  4.0, 14.0,  6.0,
		 3.0, 11.0,  1.0,  9.0,
		15.0,  7.0, 13.0,  5.0
	);
	return (m[idx] / 16.0) - 0.5;
}

void fragment() {
	if (!enabled) {
		discard;
	}
	vec2 px = max(SCREEN_PIXEL_SIZE * pixel_size, SCREEN_PIXEL_SIZE);
	vec2 cell = floor(SCREEN_UV / px);
	vec2 snapped_uv = (cell + vec2(0.5)) * px;
	vec3 col = textureLod(screen_texture, snapped_uv, 0.0).rgb;

	// Warm retro saturation punch so emerald felt, walnut, and solids pop cleanly
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(luma), col, saturation_boost);

	// Ordered Bayer dithering + gentle color banding
	float d = bayer4x4(cell) * (dither_strength / color_levels);
	col = floor(clamp(col + vec3(d), 0.0, 1.0) * color_levels + 0.5) / color_levels;

	// Subtle crisp dark edge vignette keeping focus on the felt
	vec2 v = SCREEN_UV - vec2(0.5);
	float vig = 1.0 - dot(v, v) * 0.22;
	COLOR = vec4(col * vig, 1.0);
}
