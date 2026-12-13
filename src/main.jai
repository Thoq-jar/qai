main :: () {
    read_success, cards_json := read_cards("cards.json");
    if !read_success return;
    defer free(cards_json);

    parse_success, cards := parse_cards(cards_json);
    if !parse_success return;

    question_loop(cards);
}

rate :: (card: Card) -> Rating {
    print(" Rate this question from 0 (again!) 1 (easy) 2 (good) 3 (hard)\n");

    rating := read_line_dynamic("   Rating > ");
    val, ok := string_to_int(rating);
    if !ok {
        print("invalid number\n");
        return rate(card);
    }

    if val > 3 {
        print("out of range of: 0-3!\n");
        return rate(card);
    }

    return rating_from_number(val);
}

post_question :: (card: Card) -> QuestionMetadata {
    now := current_time_consensus();
    rating := rate(card);
    reask := get_next_appearence_from_rating(rating, now);

    return .{card = card, time = now, reask = reask, rating = rating};
}

ask_overdue :: (session: *Session) {
    overdue := session_get_overdue(session.*);
    if !overdue {
        return;
    }

    for overdue {
        result := ask(it.card);
        session_add_metadata(session, result);
    }
}

ask :: (card: Card) -> QuestionMetadata {
    print("Question: %\n", card.question);
    response := trim(read_line_dynamic("> "));

    print(" you said: %\n", response);
    print(" correct:  %\n", card.answer);

    return post_question(card);
}

question_loop :: (cards: [..] Card) {
    session := session_create();
    defer session_destroy(*session);

    while true {
        for cards {
            ask_overdue(*session);
            session_add_metadata(*session, ask(it));
        }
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
