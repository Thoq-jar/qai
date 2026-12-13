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
        bytes_read := read(STDIN_FILENO, chunk.data, chunk.count);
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
