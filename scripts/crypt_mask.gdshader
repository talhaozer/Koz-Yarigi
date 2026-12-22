shader_type canvas_item;
render_mode unshaded;

uniform sampler2D shadows : filter_nearest, repeat_disable;
uniform sampler2D tiles : filter_nearest, repeat_disable;
uniform sampler2D stone : source_color, filter_nearest, repeat_disable;
uniform vec2 eye;
varying vec2 point;

void vertex() {
	point = VERTEX;
}

bool blocked(vec2 p) {
	vec2 uv = (p - floor(eye)) / vec2(textureSize(shadows, 0)) + vec2(0.5);
	return any(greaterThan(abs(uv - vec2(0.5)), vec2(0.5))) || texture(shadows, uv).a > 0.5;
}

bool floor_at(vec2 p) {
	return texture(tiles, p / vec2(textureSize(stone, 0))).a > 0.5;
}

void fragment() {
	vec2 p = floor(point) + vec2(0.5);
	vec4 cover = vec4(0.0,0.0,0.0,1.0);
	if (floor_at(p)) {
		if (!blocked(p)) {
			cover.a = 0.0;
		}
	} else {
		// Vertical wall art projects up to 45 pixels above its ground contact.
		// Only the face at a visible foot can appear, never the room beyond.
		vec2 foot = vec2(p.x, (floor(p.y/16.0)+1.0)*16.0+0.5);
		for (int i=0; i<3; i++) {
			if (floor_at(foot)) {
				if (foot.y-p.y <= 45.0 && eye.y >= foot.y && !blocked(foot)) {
					vec3 brick = texture(stone,p / vec2(textureSize(stone,0))).rgb;
					float local = 1.0-smoothstep(15.0,120.0,distance(eye,foot));
					float fade = 1.0-smoothstep(22.0,46.0,foot.y-p.y);
					cover.rgb = brick * (vec3(0.16,0.16,0.25)+local*vec3(0.52,0.45,0.34))*fade;
					if (distance(eye,foot)<21.0 && foot.y-p.y<19.0) {
						cover.a = 0.0;
					}
				}
				break;
			}
			foot.y += 16.0;
		}
	}
	COLOR = cover;
}
