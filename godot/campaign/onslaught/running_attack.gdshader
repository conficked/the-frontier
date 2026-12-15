shader_type canvas_item;

uniform sampler2D walk : source_color, filter_nearest, repeat_disable;
uniform int stride;
uniform int foot_end;
uniform int bob;
uniform bool baked_shadow;
uniform vec4 shadow_ink : source_color;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	// Both strips use the same 100px Zerie canvas. UV includes the attack atlas offset.
	ivec2 pixel = ivec2(UV * vec2(textureSize(TEXTURE, 0)));
	ivec2 local = ivec2(pixel.x % 100, pixel.y);
	ivec2 pose = pixel - ivec2(0, bob);
	vec4 ink = texelFetch(TEXTURE, ivec2(pixel.x, clamp(pose.y, 0, 99)), 0);
	if (local.x >= 46 && local.x < foot_end && pose.y >= 55 && local.y <= 57) {
		ink = texelFetch(walk, local + ivec2(stride * 100, 0), 0);
	}
	// Only the Soldier has an opaque shadow painted directly into the attack sheet.
	if (baked_shadow && (ink.a == 0.0 || distance(ink.rgb, shadow_ink.rgb) < 0.002)) {
		vec4 original = texelFetch(TEXTURE, pixel, 0);
		ink = distance(original.rgb, shadow_ink.rgb) < 0.002 ? original : vec4(0.0);
	}
	COLOR = ink * tint;
}
