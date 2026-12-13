#version 330

uniform sampler2D font_texture;

in vec2 fragment_uv;
in vec4 fragment_color;

out vec4 output_color;

void main() {
    output_color = vec4(fragment_color.rgb, fragment_color.a * texture(font_texture, fragment_uv).r);
}
