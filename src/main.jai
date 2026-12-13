DEFAULT_CARDS_PATH :: "cards.json";

WINDOW_WIDTH          :: 1024;
WINDOW_HEIGHT         :: 720;
WINDOW_MINIMUM_WIDTH  :: 560;
WINDOW_MINIMUM_HEIGHT :: 520;

main :: () {
    arguments := get_command_line_arguments();
    defer array_free(arguments);
    cards_path := ifx arguments.count > 1 then arguments[1] else DEFAULT_CARDS_PATH;

    read_success, cards_json := read_cards(cards_path);
    if !read_success return;
    defer free(cards_json);

    parse_success, cards := parse_cards(cards_json);
    if !parse_success return;

    platform_install_quit_handler();

    session_path := session_path_for_deck(cards_path);
    defer free(session_path);

    session_create_ok, session := session_create_from_disk(session_path);
    if !session_create_ok {
        print("failed to load session from disk, creating a new one...\n");
    }
    defer session_destroy(*session);

    review := review_create(cards, *session, session_path);
    run_window(*review);

    session_save_to_disk(session, session_path);
}

run_window :: (review: *Review) {
    platform_prepare_video();

    if SDL_Init(SDL_INIT_VIDEO) != 0 {
        print("Could not initialize SDL: %\n", to_string(SDL_GetError()));
        return;
    }
    defer SDL_Quit();

    SDL_GL_SetAttribute(SDL_GL_CONTEXT_MAJOR_VERSION, 3);
    SDL_GL_SetAttribute(SDL_GL_CONTEXT_MINOR_VERSION, 3);
    SDL_GL_SetAttribute(SDL_GL_CONTEXT_PROFILE_MASK, xx SDL_GL_CONTEXT_PROFILE_CORE);

    initial_scale := platform_display_content_scale(0);
    window_flags := SDL_WINDOW_OPENGL | SDL_WINDOW_RESIZABLE | SDL_WINDOW_ALLOW_HIGHDPI | SDL_WINDOW_HIDDEN;
    window := SDL_CreateWindow("QAI", SDL_WINDOWPOS_CENTERED, SDL_WINDOWPOS_CENTERED, xx (WINDOW_WIDTH * initial_scale), xx (WINDOW_HEIGHT * initial_scale), window_flags);
    if window == null {
        print("Could not create window: %\n", to_string(SDL_GetError()));
        return;
    }
    defer SDL_DestroyWindow(window);
    SDL_SetWindowMinimumSize(window, xx (WINDOW_MINIMUM_WIDTH * initial_scale), xx (WINDOW_MINIMUM_HEIGHT * initial_scale));
    platform_follow_system_theme(window);
    SDL_ShowWindow(window);

    gl_context := SDL_GL_CreateContext(window);
    if !gl_context {
        print("Could not create OpenGL context: %\n", to_string(SDL_GetError()));
        return;
    }
    defer SDL_GL_DeleteContext(gl_context);

    SDL_GL_SetSwapInterval(1);
    gl_load(*gl, SDL_GL_GetProcAddress);

    imgui_context := ImGui.CreateContext();
    defer ImGui.DestroyContext(imgui_context);

    imgui_backend_init(window);
    defer imgui_backend_shutdown();

    card_art_load();
    defer card_art_unload();

    ImGui.GetIO().IniFilename = null;
    display_scale := query_display_scale(window);
    ui_apply_scale(display_scale);

    while !should_quit {
        if !process_events(window) break;

        current_scale := query_display_scale(window);
        if current_scale != display_scale {
            display_scale = current_scale;
            ui_apply_scale(display_scale);
            imgui_backend_rebuild_font_texture();
        }

        imgui_backend_new_frame(window);
        ImGui.NewFrame();
        imgui_backend_update_cursor();

        review_update(review);
        ui_draw(review);

        ImGui.Render();
        render_frame();
        SDL_GL_SwapWindow(window);
        reset_temporary_storage();
    }
}

process_events :: (window: *SDL_Window) -> keep_running: bool {
    event: SDL_Event;
    while SDL_PollEvent(*event) {
        imgui_backend_process_event(*event);
        if event.type == SDL_QUIT return false;

        if event.type != SDL_WINDOWEVENT || event.window.windowID != SDL_GetWindowID(window) continue;
        if event.window.event == SDL_WINDOWEVENT_CLOSE return false;
        if event.window.event == SDL_WINDOWEVENT_FOCUS_GAINED platform_follow_system_theme(window);
    }

    return true;
}

query_display_scale :: (window: *SDL_Window) -> Display_Scale {
    scale: Display_Scale;
    scale.content = platform_display_content_scale(SDL_GetWindowDisplayIndex(window));

    window_width, drawable_width, unused_height: s32;
    SDL_GetWindowSize(window, *window_width, *unused_height);
    SDL_GL_GetDrawableSize(window, *drawable_width, *unused_height);
    if window_width > 0 scale.pixel = cast(float) drawable_width / window_width;

    return scale;
}

render_frame :: () {
    glClearColor(COLOR_BACKGROUND.x, COLOR_BACKGROUND.y, COLOR_BACKGROUND.z, 1);
    glClear(GL_COLOR_BUFFER_BIT);
    imgui_backend_render(ImGui.GetDrawData());
}

#import "Basic";
#import "Jaison";
#import "File";
#import "File_Utilities";
#import "String";
#import "SDL";
#import "Math";
#import "GL";
#import "stb_image";
ImGui :: #import "ImGui";

#load "platform.jai";
#load "types.jai";
#load "logic.jai";
#load "utils.jai";
#load "features.jai";
#load "imgui_backend.jai";
#load "ui.jai";
#load "art.jai";
