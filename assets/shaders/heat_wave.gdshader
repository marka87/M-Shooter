shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
uniform sampler2D scene : hint_screen_texture, filter_linear, repeat_disable;

void fragment() {
	vec2 offset = UV * 2.0 - 1.0;
	float radius = length(offset);
	float ring = 1.0 - smoothstep(0.0, 0.3, abs(radius - 0.63));
	vec2 ripple = offset * sin(28.0 * radius - TIME * 35.0);
	ALBEDO = texture(scene, SCREEN_UV + ripple * 0.009).rgb;
	ALPHA = ring * 0.65;
}
