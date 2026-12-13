imgui_backend_init :: (window: *SDL_Window) {
    io := ImGui.GetIO();
    for KEY_MAPPINGS io.KeyMap[it.imgui_key] = it.native_key;

    io.SetClipboardTextFn = set_clipboard_text;
    io.GetClipboardTextFn = get_clipboard_text;
    io.ClipboardUserData = null;
    io.ImeWindowHandle = platform_native_window_handle(window);

    for CURSOR_MAPPINGS state.cursors[it_index] = SDL_CreateSystemCursor(it.system_cursor);
}

imgui_backend_shutdown :: () {
    for state.cursors if it SDL_FreeCursor(it);

    if state.font_texture glDeleteTextures(1, *state.font_texture);
    if state.shader_program glDeleteProgram(state.shader_program);
    if state.vertex_buffer glDeleteBuffers(1, *state.vertex_buffer);
    if state.index_buffer glDeleteBuffers(1, *state.index_buffer);
    if state.vertex_array glDeleteVertexArrays(1, *state.vertex_array);

    ImGui.GetIO().Fonts.TexID = null;
    state = .{};
}

imgui_backend_process_event :: (event: *SDL_Event) {
    io := ImGui.GetIO();

    if event.type == {
        case SDL_MOUSEWHEEL;
            if event.wheel.y > 0 state.mouse_wheel = 1;
            if event.wheel.y < 0 state.mouse_wheel = -1;

        case SDL_MOUSEBUTTONDOWN;
            if event.button.button == SDL_BUTTON_LEFT   state.mouse_pressed[0] = true;
            if event.button.button == SDL_BUTTON_RIGHT  state.mouse_pressed[1] = true;
            if event.button.button == SDL_BUTTON_MIDDLE state.mouse_pressed[2] = true;

        case SDL_TEXTINPUT;
            io.AddInputCharactersUTF8(io, xx event.text.text.data);

        case SDL_KEYDOWN; #through;
        case SDL_KEYUP;
            key := event.key.keysym.sym & ~SCANCODE_KEY_FLAG;
            if key >= 0 && key < LEGACY_NATIVE_KEY_COUNT io.KeysDown[key] = event.type == SDL_KEYDOWN;

            modifiers := SDL_GetModState();
            io.KeyShift = (modifiers & KMOD_SHIFT) != 0;
            io.KeyCtrl  = (modifiers & KMOD_CTRL) != 0;
            io.KeyAlt   = (modifiers & KMOD_ALT) != 0;
            io.KeySuper = (modifiers & KMOD_GUI) != 0;
    }
}

imgui_backend_new_frame :: (window: *SDL_Window) {
    if !state.font_texture create_device_objects();

    io := ImGui.GetIO();

    window_width, window_height, drawable_width, drawable_height: s32;
    SDL_GetWindowSize(window, *window_width, *window_height);
    SDL_GL_GetDrawableSize(window, *drawable_width, *drawable_height);
    io.DisplaySize = .{xx window_width, xx window_height};
    if window_width > 0 && window_height > 0 {
        io.DisplayFramebufferScale = .{cast(float) drawable_width / window_width, cast(float) drawable_height / window_height};
    }

    counter := SDL_GetPerformanceCounter();
    if state.previous_counter {
        io.DeltaTime = cast(float) (cast(float64) (counter - state.previous_counter) / SDL_GetPerformanceFrequency());
    } else {
        io.DeltaTime = 1.0 / 60.0;
    }
    state.previous_counter = counter;

    mouse_x, mouse_y: s32;
    mouse_buttons := SDL_GetMouseState(*mouse_x, *mouse_y);
    if SDL_GetWindowFlags(window) & SDL_WINDOW_MOUSE_FOCUS {
        io.MousePos = .{xx mouse_x, xx mouse_y};
    } else {
        io.MousePos = .{-FLOAT32_MAX, -FLOAT32_MAX};
    }

    io.MouseDown[0] = state.mouse_pressed[0] || (mouse_buttons & SDL_BUTTON(SDL_BUTTON_LEFT)) != 0;
    io.MouseDown[1] = state.mouse_pressed[1] || (mouse_buttons & SDL_BUTTON(SDL_BUTTON_RIGHT)) != 0;
    io.MouseDown[2] = state.mouse_pressed[2] || (mouse_buttons & SDL_BUTTON(SDL_BUTTON_MIDDLE)) != 0;
    for *state.mouse_pressed it.* = false;

    io.MouseWheel = state.mouse_wheel;
    state.mouse_wheel = 0;

    SDL_ShowCursor(xx !io.MouseDrawCursor);
}

imgui_backend_update_cursor :: () {
    cursor := ImGui.GetMouseCursor();
    for CURSOR_MAPPINGS {
        if it.imgui_cursor == cursor SDL_SetCursor(state.cursors[it_index]);
    }
}

imgui_backend_rebuild_font_texture :: () {
    if !state.font_texture return;

    glDeleteTextures(1, *state.font_texture);
    create_font_texture();
}

imgui_backend_render :: (draw_data: *ImGui.ImDrawData) {
    io := ImGui.GetIO();
    framebuffer_width := io.DisplaySize.x * io.DisplayFramebufferScale.x;
    framebuffer_height := io.DisplaySize.y * io.DisplayFramebufferScale.y;
    if framebuffer_width <= 0 || framebuffer_height <= 0 return;
    draw_data.ScaleClipRects(draw_data, *io.DisplayFramebufferScale);

    glEnable(GL_BLEND);
    glBlendEquation(GL_FUNC_ADD);
    glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
    glDisable(GL_CULL_FACE);
    glDisable(GL_DEPTH_TEST);
    glEnable(GL_SCISSOR_TEST);
    glViewport(0, 0, xx framebuffer_width, xx framebuffer_height);

    projection := transpose(orthographic_projection_matrix(0, io.DisplaySize.x, io.DisplaySize.y, 0, 0, 1));
    glUseProgram(state.shader_program);
    glUniform1i(state.texture_location, 0);
    glUniformMatrix4fv(state.projection_location, 1, GL_FALSE, xx *projection);
    glBindVertexArray(state.vertex_array);
    glActiveTexture(GL_TEXTURE0);

    for list_index: 0..draw_data.CmdListsCount - 1 {
        command_list := draw_data.CmdLists[list_index];

        glBindBuffer(GL_ARRAY_BUFFER, state.vertex_buffer);
        glBufferData(GL_ARRAY_BUFFER, command_list.VtxBuffer.Size * size_of(ImGui.ImDrawVert), command_list.VtxBuffer.Data, GL_STREAM_DRAW);
        glBindBuffer(GL_ELEMENT_ARRAY_BUFFER, state.index_buffer);
        glBufferData(GL_ELEMENT_ARRAY_BUFFER, command_list.IdxBuffer.Size * size_of(ImGui.ImDrawIdx), command_list.IdxBuffer.Data, GL_STREAM_DRAW);

        index_offset: *ImGui.ImDrawIdx;
        for command_index: 0..command_list.CmdBuffer.Size - 1 {
            command := *command_list.CmdBuffer.Data[command_index];
            command_offset := index_offset;
            index_offset += command.ElemCount;

            if command.UserCallback {
                command.UserCallback(command_list, command);
                continue;
            }

            clip := command.ClipRect;
            glBindTexture(GL_TEXTURE_2D, xx command.TextureId);
            glScissor(xx clip.x, xx (framebuffer_height - clip.w), xx (clip.z - clip.x), xx (clip.w - clip.y));
            glDrawElements(GL_TRIANGLES, command.ElemCount, GL_UNSIGNED_SHORT, command_offset);
        }
    }

    glDisable(GL_SCISSOR_TEST);
}

#scope_file

Backend_State :: struct {
    previous_counter: u64;
    mouse_pressed: [3] bool;
    mouse_wheel: float;
    cursors: [CURSOR_MAPPINGS.count] *SDL_Cursor;

    font_texture: GLuint;
    shader_program: GLuint;
    texture_location: GLint;
    projection_location: GLint;
    vertex_buffer: GLuint;
    index_buffer: GLuint;
    vertex_array: GLuint;
}

state: Backend_State;

LEGACY_NATIVE_KEY_COUNT :: 512;
SCANCODE_KEY_FLAG :: (cast(SDL_Keycode) 1) << 30;

Key_Mapping :: struct {
    imgui_key: ImGui.Key;
    native_key: s32;
}

KEY_MAPPINGS :: Key_Mapping.[
    .{.Tab,        cast(s32) SDLK_TAB},
    .{.LeftArrow,  cast(s32) SDL_SCANCODE_LEFT},
    .{.RightArrow, cast(s32) SDL_SCANCODE_RIGHT},
    .{.UpArrow,    cast(s32) SDL_SCANCODE_UP},
    .{.DownArrow,  cast(s32) SDL_SCANCODE_DOWN},
    .{.PageUp,     cast(s32) SDL_SCANCODE_PAGEUP},
    .{.PageDown,   cast(s32) SDL_SCANCODE_PAGEDOWN},
    .{.Home,       cast(s32) SDL_SCANCODE_HOME},
    .{.End,        cast(s32) SDL_SCANCODE_END},
    .{.Delete,     cast(s32) SDLK_DELETE},
    .{.Backspace,  cast(s32) SDLK_BACKSPACE},
    .{.Enter,      cast(s32) SDLK_RETURN},
    .{.Escape,     cast(s32) SDLK_ESCAPE},
    .{.Space,      cast(s32) SDLK_SPACE},
    .{._1,         cast(s32) SDLK_1},
    .{._2,         cast(s32) SDLK_2},
    .{._3,         cast(s32) SDLK_3},
    .{._4,         cast(s32) SDLK_4},
    .{.A,          cast(s32) SDLK_a},
    .{.C,          cast(s32) SDLK_c},
    .{.V,          cast(s32) SDLK_v},
    .{.X,          cast(s32) SDLK_x},
    .{.Y,          cast(s32) SDLK_y},
    .{.Z,          cast(s32) SDLK_z},
];

Cursor_Mapping :: struct {
    imgui_cursor: ImGui.MouseCursor;
    system_cursor: SDL_SystemCursor;
}

CURSOR_MAPPINGS :: Cursor_Mapping.[
    .{.Arrow,      .ARROW},
    .{.TextInput,  .IBEAM},
    .{.ResizeAll,  .SIZEALL},
    .{.ResizeNS,   .SIZENS},
    .{.ResizeEW,   .SIZEWE},
    .{.ResizeNESW, .SIZENESW},
    .{.ResizeNWSE, .SIZENWSE},
    .{.Hand,       .HAND},
    .{.NotAllowed, .NO},
];

VERTEX_POSITION_OFFSET :: #run member_offset(ImGui.ImDrawVert, "pos");
VERTEX_UV_OFFSET       :: #run member_offset(ImGui.ImDrawVert, "uv");
VERTEX_COLOR_OFFSET    :: #run member_offset(ImGui.ImDrawVert, "col");

VERTEX_SHADER_SOURCE :: #string END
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
END

FRAGMENT_SHADER_SOURCE :: #string END
#version 330
uniform sampler2D font_texture;
in vec2 fragment_uv;
in vec4 fragment_color;
out vec4 output_color;
void main() {
    output_color = vec4(fragment_color.rgb, fragment_color.a * texture(font_texture, fragment_uv).r);
}
END

get_clipboard_text :: (user_data: *void) -> *u8 #c_call {
    return SDL_GetClipboardText();
}

set_clipboard_text :: (user_data: *void, text: *u8) #c_call {
    SDL_SetClipboardText(text);
}

create_device_objects :: () {
    vertex_shader := compile_shader(GL_VERTEX_SHADER, VERTEX_SHADER_SOURCE);
    fragment_shader := compile_shader(GL_FRAGMENT_SHADER, FRAGMENT_SHADER_SOURCE);
    defer glDeleteShader(vertex_shader);
    defer glDeleteShader(fragment_shader);

    state.shader_program = glCreateProgram();
    glAttachShader(state.shader_program, vertex_shader);
    glAttachShader(state.shader_program, fragment_shader);
    glLinkProgram(state.shader_program);

    state.texture_location = glGetUniformLocation(state.shader_program, "font_texture");
    state.projection_location = glGetUniformLocation(state.shader_program, "projection");
    position_location: GLuint = xx glGetAttribLocation(state.shader_program, "position");
    uv_location: GLuint = xx glGetAttribLocation(state.shader_program, "uv");
    color_location: GLuint = xx glGetAttribLocation(state.shader_program, "color");

    glGenBuffers(1, *state.vertex_buffer);
    glGenBuffers(1, *state.index_buffer);
    glGenVertexArrays(1, *state.vertex_array);
    glBindVertexArray(state.vertex_array);
    glBindBuffer(GL_ARRAY_BUFFER, state.vertex_buffer);

    stride :: size_of(ImGui.ImDrawVert);
    glEnableVertexAttribArray(position_location);
    glEnableVertexAttribArray(uv_location);
    glEnableVertexAttribArray(color_location);
    glVertexAttribPointer(position_location, 2, GL_FLOAT, GL_FALSE, stride, cast(*void) VERTEX_POSITION_OFFSET);
    glVertexAttribPointer(uv_location, 2, GL_FLOAT, GL_FALSE, stride, cast(*void) VERTEX_UV_OFFSET);
    glVertexAttribPointer(color_location, 4, GL_UNSIGNED_BYTE, GL_TRUE, stride, cast(*void) VERTEX_COLOR_OFFSET);
    glBindVertexArray(0);

    create_font_texture();
}

compile_shader :: (kind: GLenum, source: string) -> GLuint {
    shader := glCreateShader(kind);
    _glShaderSource(shader, source);
    glCompileShader(shader);
    return shader;
}

create_font_texture :: () {
    io := ImGui.GetIO();
    pixels: *u8;
    width, height, bytes_per_pixel: s32;
    io.Fonts.GetTexDataAsAlpha8(io.Fonts, *pixels, *width, *height, *bytes_per_pixel);

    glGenTextures(1, *state.font_texture);
    glBindTexture(GL_TEXTURE_2D, state.font_texture);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
    glPixelStorei(GL_UNPACK_ALIGNMENT, 1);
    glTexImage2D(GL_TEXTURE_2D, 0, GL_RED, xx width, xx height, 0, GL_RED, GL_UNSIGNED_BYTE, pixels);

    io.Fonts.TexID = xx state.font_texture;
}

member_offset :: ($T: Type, member_name: string) -> s64 {
    for type_info(T).members {
        if it.name == member_name return it.offset_in_bytes;
    }

    assert(false, "Unknown member '%'.", member_name);
    return -1;
}
