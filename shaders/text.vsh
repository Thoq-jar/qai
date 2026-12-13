#version 330

uniform mat4 projection;

in vec2 position;
in vec2 uv;
in vec4 color;

out vec2 fragment_uv;
out vec4 fragment_color;

void main() {
    fragment_uv = uv;
    fragment_color = color;
    gl_Position = projection * vec4(position, 0, 1);
}
