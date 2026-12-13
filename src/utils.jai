should_quit: bool;

#if OS == .LINUX || OS == .MACOS {
    #import "POSIX";

    install_quit_handler :: () {
        signal_action: sigaction_t;
        signal_action.sa_handler = handle_quit_signal;
        sigemptyset(*signal_action.sa_mask);
        sigaction(SIGINT, *signal_action, null);
    }

    handle_quit_signal :: (signal_number: s32) #c_call {
        should_quit = true;
    }

    read_standard_input :: (buffer: [] u8) -> s64 {
        return read(STDIN_FILENO, buffer.data, cast(u64) buffer.count);
    }
} else {
    kernel32_library :: #system_library "kernel32";

    STANDARD_INPUT_HANDLE :: 0xFFFF_FFF6; // (DWORD) -10
    CONTROL_C_EVENT       :: 0;
    CONTROL_BREAK_EVENT   :: 1;

    get_standard_handle :: (handle_kind: u32) -> *void #foreign kernel32_library "GetStdHandle";
    read_file :: (file: *void, buffer: *void, bytes_to_read: u32, bytes_read: *u32, overlapped: *void) -> s32 #foreign kernel32_library "ReadFile";
    set_console_control_handler :: (handler: (control_type: u32) -> s32 #c_call, add: s32) -> s32 #foreign kernel32_library "SetConsoleCtrlHandler";

    install_quit_handler :: () {
        set_console_control_handler(handle_quit_control, 1);
    }

    handle_quit_control :: (control_type: u32) -> s32 #c_call {
        if control_type == CONTROL_C_EVENT || control_type == CONTROL_BREAK_EVENT {
            should_quit = true;
            return 1;
        }
        return 0;
    }

    read_standard_input :: (buffer: [] u8) -> s64 {
        bytes_read: u32;
        input_handle := get_standard_handle(STANDARD_INPUT_HANDLE);
        success := read_file(input_handle, buffer.data, cast(u32) buffer.count, *bytes_read, null);
        if !success return -1;
        return bytes_read;
    }
}

read_cards :: (path: string) -> (bool, string) {
    cards_json, success := read_entire_file(path);
    if !success {
        print("Failed to read file.\n");
        return false, "";
    }

    return true, cards_json;
}

parse_cards :: (cards_raw: string) -> (bool, [..] Card) {
    parse_success, cards_raw := json_parse_string(cards_raw, Cards);
    if !parse_success {
        print("Failed to parse JSON.\n");
        cards: [..] Card;
        return false, cards;
    }

    return true, cards_raw.cards;
}

read_line_dynamic :: (prompt: string = "") -> string {
    print(prompt);

    builder: String_Builder;
    defer free_buffers(*builder);

    chunk: [128] u8;
    while true {
        bytes_read := read_standard_input(chunk);
        if bytes_read <= 0 {
            should_quit = true;
            break;
        }

        for 0..bytes_read - 1 {
            char := chunk[it];
            if char == #char "\n" {
                return builder_to_string(*builder);
            }
            if char != #char "\r" {
                append(*builder, char);
            }
        }
    }

    return builder_to_string(*builder);
}

rating_from_number :: (num: int) -> Rating {
    assert(num >= 0 && num <= cast(int) Rating.HARD);
    return cast(Rating) num;
}

minutes_to_apollo :: (minutes: s64) -> Apollo_Time {
    return seconds_to_apollo(minutes * 60);
}

days_to_apollo :: (days: s64) -> Apollo_Time {
    return seconds_to_apollo(days * 24 * 60 * 60);
}

operator == :: (a: Card, b: Card) -> bool {
    return a.question == b.question
        && a.answer   == b.answer;
}
