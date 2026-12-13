should_quit: bool;

handle_sigint :: (sig: s32) #c_call {
    should_quit = true;
}

main :: () {
    read_success, cards_json := read_cards("cards.json");
    if !read_success return;
    defer free(cards_json);

    parse_success, cards := parse_cards(cards_json);
    if !parse_success return;

    sa: sigaction_t;
    sa.sa_handler = handle_sigint;
    sigemptyset(*sa.sa_mask);
    sigaction(SIGINT, *sa, null);

    session_create_ok, session := session_create_from_disk("session.json");
    if !session_create_ok {
        print("failed to load session from disk, creating a new one...\n");
    }
    defer session_destroy(*session);

    question_loop(cards, *session);

    //todo: more than one name (when ui happens or by deck name).
    ok := session_save_to_disk(session, "session.json");
    _ = ok; //todo: show error in ui when happens.
}

rate :: (card: Card) -> Rating, bool {
    while !should_quit {
        print(" Rate this question from 0 (again!) 1 (easy) 2 (good) 3 (hard)\n");
        input := read_line_dynamic("   Rating > ");
        if should_quit break;

        value, parsed := string_to_int(input);
        if !parsed {
            print("invalid number\n");
            continue;
        }
        if value < 0 || value > 3 {
            print("out of range of: 0-3!\n");
            continue;
        }
        return rating_from_number(value), true;
    }

    empty_rating: Rating;
    return empty_rating, false;
}

post_question :: (card: Card) -> QuestionMetadata, bool {
    now := current_time_consensus();
    rating, rated := rate(card);
    if !rated {
        empty_metadata: QuestionMetadata;
        return empty_metadata, false;
    }
    reask := get_next_appearence_from_rating(rating, now);
    return .{card = card, time = now, reask = reask, rating = rating}, true;
}

ask :: (card: Card) -> QuestionMetadata, bool {
    print("Question: %\n", card.question);
    response := trim(read_line_dynamic("> "));
    if should_quit {
        empty_metadata: QuestionMetadata;
        return empty_metadata, false;
    }

    print(" you said: %\n", response);
    print(" correct:  %\n", card.answer);
    metadata, answered := post_question(card);
    return metadata, answered;
}

ask_overdue :: (session: *Session) -> bool {
    overdue := session_get_overdue(session.*);
    defer array_free(overdue);

    for overdue {
        result, answered := ask(it.card);
        if !answered return false;
        session_upsert(session, result);
    }
    return true;
}

question_loop :: (cards: [..] Card, session: *Session) {
    while !should_quit {
        if !ask_overdue(session) return;

        card, found := find_unasked_card(cards, session.*);
        if !found {
            wait_for_overdue(session.*);
            continue;
        }

        result, answered := ask(card);
        if !answered return;
        session_upsert(session, result);
    }
}

find_unasked_card :: (cards: [..] Card, session: Session) -> Card, bool {
    for cards {
        if !session_has_card(session, it) return it, true;
    }

    empty_card: Card;
    return empty_card, false;
}

wait_for_overdue :: (session: Session) {
    print("Nothing due, waiting for the next question (Ctrl+C to quit).\n");
    while !should_quit && !session_has_overdue(session) {
        sleep_milliseconds(500);
    }
}

#import "Basic";
#import "Jaison";
#import "File";
#import "POSIX";
#import "String";

#load "types.jai";
#load "logic.jai";
#load "utils.jai";
