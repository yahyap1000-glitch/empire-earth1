shader_type canvas_item;
// Procedural 2.5D battlefield ground: grass / dirt patches blended by low-frequency noise.
uniform sampler2D grass : source_color, repeat_enable, filter_linear;
uniform sampler2D dirt : source_color, repeat_enable, filter_linear;
uniform sampler2D nz : repeat_enable, filter_linear;
uniform vec2 origin = vec2(0.0);
uniform vec2 map_size = vec2(2400.0, 1130.0);
uniform float tile = 384.0;
varying vec2 wp;

void vertex() {
	wp = VERTEX + origin;
}

uniform int quality = 2;   // 0 = grass + 1 noise, 1 = + dirt patches, 2 = full

void fragment() {
	vec2 uv = wp / tile;
	vec3 g = texture(grass, uv).rgb;
	vec3 c;
	float n2 = 0.5;
	if (quality == 0) {
		n2 = texture(nz, wp / 380.0 + vec2(0.37)).g;
		c = g * (0.86 + 0.28 * n2);
	} else {
		n2 = texture(nz, wp / 380.0 + vec2(0.37)).g;
		float n1 = texture(nz, wp / 1500.0).r;
		vec3 d = texture(dirt, uv * 1.3).rgb;
		float m = smoothstep(0.58, 0.70, n1 * 0.72 + n2 * 0.28);
		c = mix(g, d, m * 0.88);
		if (quality >= 2) {
			vec3 g2 = texture(grass, uv * 0.31 + vec2(0.5, 0.17)).rgb;
			c = mix(c, mix(c, g2, 0.5), 1.0 - m);
			c += (texture(nz, wp / 70.0).b - 0.5) * 0.10;
		}
		c *= 0.86 + 0.28 * n2;
	}
	float ed = min(min(wp.x, map_size.x - wp.x), min(wp.y, map_size.y - wp.y));
	c *= mix(0.45, 1.0, smoothstep(-60.0, 200.0, ed));
	COLOR = vec4(c, 1.0);
}
