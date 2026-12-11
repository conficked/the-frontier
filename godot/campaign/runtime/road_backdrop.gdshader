shader_type canvas_item;
render_mode unshaded;
uniform sampler2D west : source_color, filter_nearest, repeat_disable;
uniform sampler2D east : source_color, filter_nearest, repeat_disable;
uniform vec2 origins_y;
uniform vec2 depth_start;
uniform float draw_top;
uniform float draw_height;
uniform bool panorama;

vec4 scenery(sampler2D art, vec2 pixel, float depth_y) {
	vec2 size = vec2(textureSize(art, 0));
	float bottom = size.y - 1.0;
	float mirrored_y = pixel.y < 0.0 ? -pixel.y : min(pixel.y, 2.0 * bottom - pixel.y);
	vec2 uv = (floor(vec2(pixel.x, mirrored_y)) + 0.5) / size;
	vec4 c = texture(art, clamp(uv, vec2(0.0), vec2(1.0)));
	float depth = smoothstep(0.0, 215.0, pixel.y - depth_y);
	float beyond = max(-pixel.y, pixel.y - bottom);
	vec3 fog = texture(art, vec2(0.5, clamp(uv.y, 0.0, 1.0))).rgb;
	return vec4(mix(mix(c.rgb, fog, smoothstep(22.0, 220.0, beyond)), vec3(0.025, 0.041, 0.051), depth * 0.85), c.a);
}

void fragment() {
	float world_y = draw_top + UV.y * draw_height;
	float wide = float(textureSize(west, 0).x);
	vec4 a = scenery(west, vec2(panorama ? UV.x * wide : wide - 1.0 - UV.x * 256.0, world_y - origins_y.x), depth_start.x);
	vec4 b = scenery(east, vec2((1.0 - UV.x) * 256.0, world_y - origins_y.y), depth_start.y);
	float lean = 0.10 * sin(world_y * 0.008 + 0.42) + clamp((world_y - 250.0) * 0.00023, -0.10, 0.10);
	COLOR = panorama ? a : mix(a, b, smoothstep(0.14 + lean, 0.85 + lean, UV.x));
}
