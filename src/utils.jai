read_cards :: (path: string) -> (bool, string) {
    cards_json, success := read_entire_file(path);
    if !success {
        print("Failed to read deck '%'.\n", path);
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

embed_file :: (path: string) -> string {
    file, ok := read_entire_file(path);
    if !ok {
        print("oh fuuuuck\n");
        return "";
    }

    return file;
}
