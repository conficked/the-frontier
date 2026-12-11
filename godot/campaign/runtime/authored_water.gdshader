shader_type canvas_item;
uniform sampler2D water_frames : filter_nearest, repeat_disable;
uniform int phase = 0;
uniform bool live = true;
void fragment() {
	vec4 base = texture(TEXTURE, UV);
	vec2 pixel = floor(UV * vec2(1280.0,480.0));
	// Replace only the vendor water's four surface rows. Banks/bridge remain above it.
	if (live && pixel.y >= 448.0 && pixel.y < 452.0 && base.a > 0.0) {
		vec2 frame_uv = vec2((mod(pixel.x,32.0)+float(phase)*32.0+0.5)/128.0,(pixel.y-448.0+0.5)/64.0);
		base = texture(water_frames,frame_uv);
	}
	COLOR = base;
}
