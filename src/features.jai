Review_Stage :: enum {
    ANSWERING;
    REVEALED;
    WAITING;
}

Review :: struct {
    cards: [..] Card;
    session: *Session;
    session_path: string;

    stage: Review_Stage;
    current_card: Card;
    answer_buffer: [1024] u8;
    focus_answer_input: bool;

    reviewed_count: int;
    save_failed: bool;
}

Deck_Statistics :: struct {
    new_count: int;
    due_count: int;
}

review_create :: (cards: [..] Card, session: *Session, session_path: string) -> Review {
    review: Review;
    review.cards = cards;
    review.session = session;
    review.session_path = session_path;
    review_advance(*review);
    return review;
}

review_update :: (review: *Review) {
    if review.stage == .WAITING && session_has_overdue(review.session.*) {
        review_advance(review);
    }
}

review_reveal :: (review: *Review) {
    if review.stage != .ANSWERING return;
    review.stage = .REVEALED;
}

review_rate :: (review: *Review, rating: Rating) {
    if review.stage != .REVEALED return;

    now := current_time_consensus();
    question := session_find_or_add(review.session, review.current_card);
    question_rate(question, rating, now);

    review.reviewed_count += 1;
    review.save_failed = !session_save_to_disk(review.session.*, review.session_path);

    review_advance(review);
}

review_typed_answer :: (review: *Review) -> string {
    return trim(to_string(review.answer_buffer.data));
}

review_card_art :: (review: *Review) -> Card_Art {
    question := session_find(review.session.*, review.current_card);
    if !question return .NEW;
    return card_art_for_rating(question.rating);
}

review_statistics :: (review: *Review) -> Deck_Statistics {
    statistics: Deck_Statistics;
    now := current_time_consensus();

    for review.cards {
        if !session_has_card(review.session.*, it) statistics.new_count += 1;
    }

    for review.session.questions {
        if it.reask <= now statistics.due_count += 1;
    }

    return statistics;
}

#scope_file

review_advance :: (review: *Review) {
    card, found := find_next_card(review.cards, review.session.*);
    if !found {
        review.stage = .WAITING;
        return;
    }

    review.current_card = card;
    review.stage = .ANSWERING;
    review.focus_answer_input = true;
    memset(review.answer_buffer.data, 0, review.answer_buffer.count);
}

find_next_card :: (cards: [..] Card, session: Session) -> Card, bool {
    overdue, found_overdue := session_most_overdue(session);
    if found_overdue return overdue.card, true;

    unasked_card, found_unasked := find_unasked_card(cards, session);
    return unasked_card, found_unasked;
}

find_unasked_card :: (cards: [..] Card, session: Session) -> Card, bool {
    for cards {
        if !session_has_card(session, it) return it, true;
    }

    empty_card: Card;
    return empty_card, false;
}
