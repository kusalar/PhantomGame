shader_type canvas_item;

// Lightweight subtle glitch shader for neon UI titles.
uniform float glitch_strength : hint_range(0.0, 0.05) = 0.0;

void fragment() {
	vec2 uv = UV;
	float wave = sin(uv.y * 45.0 + TIME * 24.0);
	float offset = step(0.75, abs(wave)) * glitch_strength * sin(TIME * 37.0);

	float r = texture(TEXTURE, uv + vec2(offset, 0.0)).r;
	float g = texture(TEXTURE, uv).g;
	float b = texture(TEXTURE, uv - vec2(offset, 0.0)).b;
	float a = texture(TEXTURE, uv).a;

	COLOR = vec4(r, g, b, a);
}
