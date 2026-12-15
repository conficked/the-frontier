shader_type canvas_item;
uniform float stride;
varying vec4 tint;
void vertex() {
	tint = COLOR;
}
void fragment() {
	vec2 p = UV / TEXTURE_PIXEL_SIZE;
	float side = p.x < 32.0 ? -1.0 : 1.0;
	float boot = smoothstep(56.0, 62.0, p.y);
	p.x -= round(side * stride * boot * 1.6);
	p.y += round(boot * max(0.0, side * stride) * 1.5);
	COLOR = p.y >= 64.0 ? vec4(0.0) : texture(TEXTURE, p * TEXTURE_PIXEL_SIZE) * tint;
}
