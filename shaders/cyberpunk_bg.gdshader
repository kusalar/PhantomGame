shader_type canvas_item;

// Lightweight animated cyberpunk perspective grid & scanline backdrop for Intel UHD.
uniform vec4 bg_color : source_color = vec4(0.02, 0.03, 0.06, 1.0);
uniform vec4 grid_color : source_color = vec4(0.0, 0.85, 1.0, 1.0);
uniform vec4 accent_color : source_color = vec4(1.0, 0.16, 0.52, 1.0);
uniform float scroll_speed : hint_range(0.05, 2.0) = 0.25;

void fragment() {
	vec2 uv = UV;
	vec3 col = bg_color.rgb;

	// Subtle vertical gradient (horizon glow)
	float horizon = smoothstep(0.0, 0.65, uv.y);
	col += accent_color.rgb * 0.08 * (1.0 - abs(uv.y - 0.52) * 3.0) * step(0.25, uv.y) * step(uv.y, 0.85);

	// Perspective-like lower grid
	if (uv.y > 0.45) {
		float p = (uv.y - 0.45) / 0.55;
		float z = 1.0 / max(p, 0.04);
		vec2 grid_uv = vec2((uv.x - 0.5) * z * 1.4, z * 0.35 + TIME * scroll_speed);
		vec2 f = abs(fract(grid_uv) - 0.5);
		float line = smoothstep(0.46, 0.495, max(f.x, f.y));
		col += grid_color.rgb * line * p * 0.35;
	}

	// Upper subtle vertical data streams
	if (uv.y <= 0.45) {
		float lane = floor(uv.x * 48.0);
		float h = fract(sin(lane * 12.9898) * 43758.5453);
		float stream = fract(uv.y * 2.5 - TIME * (0.2 + h * 0.4) + h);
		float streak = smoothstep(0.85, 1.0, stream) * step(0.7, h);
		col += grid_color.rgb * streak * 0.18;
	}

	// Lightweight CRT scanline
	float scan = sin(uv.y * 360.0) * 0.035;
	col -= scan;

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
