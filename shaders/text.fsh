#version 330

uniform sampler2D source_texture;

in vec2 fragment_uv;
in vec4 fragment_color;

out vec4 output_color;

void main() {
    output_color = fragment_color * texture(source_texture, fragment_uv);
}
