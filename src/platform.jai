should_quit: bool;

Font_Files :: struct {
    regular: string;
    bold: string;
}

#if OS == .WINDOWS {
    PLATFORM_FONT_CANDIDATES :: Font_Files.[
        .{"C:/Windows/Fonts/segoeui.ttf", "C:/Windows/Fonts/seguisb.ttf"},
        .{"C:/Windows/Fonts/arial.ttf",   "C:/Windows/Fonts/arialbd.ttf"},
    ];

    platform_install_quit_handler :: () {
        set_console_control_handler(handle_quit_control, 1);
    }

    platform_prepare_video :: () {
        SDL_SetHint("SDL_WINDOWS_DPI_AWARENESS", "permonitorv2");
        SDL_SetHint("SDL_WINDOWS_DPI_SCALING", "0");
    }

    platform_display_content_scale :: (display_index: s32) -> float {
        horizontal_dpi: float;
        if SDL_GetDisplayDPI(display_index, null, *horizontal_dpi, null) != 0 return 1;
        return horizontal_dpi / BASE_DPI;
    }

    platform_native_window_handle :: (window: *SDL_Window) -> *void {
        window_info: SDL_SysWMinfo;
        SDL_VERSION(*window_info.version);
        if SDL_GetWindowWMInfo(window, *window_info) != SDL_TRUE return null;
        return window_info.info.win.window;
    }

    platform_follow_system_theme :: (window: *SDL_Window) {
        handle := platform_native_window_handle(window);
        if !handle return;

        dark_mode: s32 = xx system_uses_dark_mode();
        result := set_window_attribute(handle, DWMWA_USE_IMMERSIVE_DARK_MODE, *dark_mode, size_of(s32));
        if result != 0 set_window_attribute(handle, DWMWA_USE_IMMERSIVE_DARK_MODE_BEFORE_20H1, *dark_mode, size_of(s32));
    }
} else {
    #if OS == .MACOS {
        PLATFORM_FONT_CANDIDATES :: Font_Files.[
            .{"/System/Library/Fonts/Supplemental/Arial.ttf", "/System/Library/Fonts/Supplemental/Arial Bold.ttf"},
            .{"/Library/Fonts/Arial.ttf",                     "/Library/Fonts/Arial Bold.ttf"},
        ];
    } else {
        PLATFORM_FONT_CANDIDATES :: Font_Files.[
            .{"/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"},
            .{"/usr/share/fonts/TTF/DejaVuSans.ttf",             "/usr/share/fonts/TTF/DejaVuSans-Bold.ttf"},
            .{"/usr/share/fonts/noto/NotoSans-Regular.ttf",      "/usr/share/fonts/noto/NotoSans-Bold.ttf"},
        ];
    }

    platform_install_quit_handler :: () {
        signal_action: POSIX.sigaction_t;
        signal_action.sa_handler = handle_quit_signal;
        POSIX.sigemptyset(*signal_action.sa_mask);
        POSIX.sigaction(POSIX.SIGINT, *signal_action, null);
    }

    platform_prepare_video :: () {
    }

    platform_display_content_scale :: (display_index: s32) -> float {
        return 1;
    }

    platform_native_window_handle :: (window: *SDL_Window) -> *void {
        return null;
    }

    platform_follow_system_theme :: (window: *SDL_Window) {
    }
}

#scope_file

#if OS == .WINDOWS {
    Registry :: #import "Windows_Registry";

    kernel32_library :: #system_library "kernel32";
    dwmapi_library   :: #system_library "dwmapi";

    BASE_DPI :: 96.0;

    CONTROL_C_EVENT     :: 0;
    CONTROL_BREAK_EVENT :: 1;

    DWMWA_USE_IMMERSIVE_DARK_MODE_BEFORE_20H1 :: 19;
    DWMWA_USE_IMMERSIVE_DARK_MODE             :: 20;

    PERSONALIZE_KEY :: "Software\\Microsoft\\Windows\\CurrentVersion\\Themes\\Personalize";

    set_console_control_handler :: (handler: (control_type: u32) -> s32 #c_call, add: s32) -> s32 #foreign kernel32_library "SetConsoleCtrlHandler";
    set_window_attribute :: (window: *void, attribute: u32, value: *void, value_size: u32) -> s32 #foreign dwmapi_library "DwmSetWindowAttribute";

    handle_quit_control :: (control_type: u32) -> s32 #c_call {
        if control_type == CONTROL_C_EVENT || control_type == CONTROL_BREAK_EVENT {
            should_quit = true;
            return 1;
        }
        return 0;
    }

    system_uses_dark_mode :: () -> bool {
        apps_use_light_theme: u32 = 1;
        value_size: u32 = size_of(u32);
        status := Registry.RegGetValueA(Registry.HKEY_CURRENT_USER, PERSONALIZE_KEY, "AppsUseLightTheme", Registry.RRF_RT_REG_DWORD, null, *apps_use_light_theme, *value_size);
        return status == 0 && apps_use_light_theme == 0;
    }
} else {
    POSIX :: #import "POSIX";

    handle_quit_signal :: (signal_number: s32) #c_call {
        should_quit = true;
    }
}
