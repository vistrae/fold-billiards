shader_type canvas_item;
// Renders a crisp hand-pixelled billiard ball with dark ink outline, top-left glossy glint,
// crescent shadow, and real 3D rolling rotation from the ball's physics quaternion.

uniform vec3 base_color : source_color = vec3(0.95, 0.78, 0.14);
uniform bool is_stripe = false;
uniform bool is_cue = false;
uniform int ball_id = 1;
uniform vec3 rot_x = vec3(1.0, 0.0, 0.0);
uniform vec3 rot_y = vec3(0.0, 1.0, 0.0);
uniform vec3 rot_z = vec3(0.0, 0.0, 1.0);
uniform float sprite_px = 16.0;
uniform sampler2D badge_tex : filter_nearest;

const vec3 INK = vec3(0.08, 0.055, 0.045);
const vec3 IVORY = vec3(0.96, 0.93, 0.85);
const vec3 RED_DOT = vec3(0.84, 0.16, 0.15);

void fragment() {
	vec2 px = floor(UV * sprite_px) + vec2(0.5);
	vec2 p = (px / sprite_px - vec2(0.5)) * 2.0;
	float r2 = dot(p, p);

	if (r2 > 1.0) {
		discard;
	} else if (r2 > 0.74) {
		COLOR = vec4(INK, 1.0);
	} else {
		vec2 np = p / sqrt(0.74);
		float nz = sqrt(max(0.0, 1.0 - dot(np, np)));
		vec3 n = vec3(np.x, nz, np.y);
		vec3 ln = vec3(dot(rot_x, n), dot(rot_y, n), dot(rot_z, n));

		vec3 col = base_color;
		bool skip_shade = false;
		if (is_cue) {
			col = IVORY;
			float d1 = length(abs(ln) - vec3(1.0, 0.0, 0.0));
			float d2 = length(abs(ln) - vec3(0.0, 1.0, 0.0));
			float d3 = length(abs(ln) - vec3(0.0, 0.0, 1.0));
			if (min(d1, min(d2, d3)) < 0.24) {
				col = RED_DOT;
			}
		} else if (ball_id == 8) {
			// Classic glossy black 8-ball with crisp centered white medallion & 8 glyph
			col = vec3(0.11, 0.11, 0.14);
			if (dot(np, np) < 0.30) {
				vec2 buv = np * 0.86 + vec2(0.5);
				float b_sample = texture(badge_tex, clamp(buv, 0.0, 1.0)).r;
				col = b_sample < 0.5 ? INK : IVORY;
				skip_shade = (b_sample < 0.5);
			}
		} else {
			if (is_stripe) {
				// Horizontal stripe belt showing bright color band with ivory top/bottom caps
				float band = abs(ln.z);
				if (band > 0.52) {
					col = IVORY;
				} else if (band > 0.42) {
					col = mix(base_color, INK, 0.32);
				}
			}
			// Rolling ivory medallion on opposite sides
			if (abs(ln.y) > 0.84) {
				col = IVORY;
			}
		}

		if (!skip_shade) {
			float ndl = dot(n, normalize(vec3(-0.48, 0.72, -0.50)));
			if (ndl > 0.80) {
				col = mix(col, vec3(1.0, 0.99, 0.94), 0.70);
			} else if (ndl > 0.44) {
				col = mix(col, vec3(1.0, 0.97, 0.90), 0.12);
			} else if (ndl < -0.08) {
				col = mix(col, vec3(0.08, 0.06, 0.10), 0.44);
			} else if (ndl < 0.14) {
				col = mix(col, vec3(0.10, 0.08, 0.11), 0.18);
			}
			vec2 glint_pos = np - vec2(-0.38, -0.38);
			if (dot(glint_pos, glint_pos) < 0.045) {
				col = vec3(1.0, 0.99, 0.95);
			}
		}

		COLOR = vec4(col, 1.0);
	}
}
