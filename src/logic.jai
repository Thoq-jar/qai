REQUIRED_GOOD_COUNT   :: 2;
GOOD_GRADUATION_DAYS  :: 1;
EASY_GRADUATION_DAYS  :: 4;
MAXIMUM_INTERVAL_DAYS :: 365;

Session :: struct {
    questions: [..] QuestionMetadata;
}

session_create :: () -> Session {
    session: Session;
    return session;
}

session_destroy :: (session: *Session) {
    array_free(session.questions);
}

session_save_to_disk :: (session: Session, path: string) -> bool {
    session_str := json_write_string(session);
    defer free(session_str);

    success := write_entire_file(path, session_str);
    if !success {
        print("Failed to save session: write to file failed.\n");
        return false;
    }

    return true;
}

session_create_from_disk :: (path: string) -> (bool, Session) {
    session_json, read_success := read_entire_file(path);
    if !read_success {
        print("Failed to read session file.\n");
        session := session_create();
        return false, session;
    }

    parse_success, session := json_parse_string(session_json, Session);
    if !parse_success {
        print("Failed to parse session file.\n");
        session_backup_or_exit(path);
        session := session_create();
        return false, session;
    }

    return true, session;
}

session_backup_or_exit :: (path: string) {
    backup_path := tprint("%.bak", path);
    if !file_move(path, backup_path) {
        print("Failed to move % to %, exiting to avoid overwriting it.\n", path, backup_path);
        exit(1);
    }

    print("Moved the unreadable session file to %.\n", backup_path);
}

session_find :: (self: Session, card: Card) -> *QuestionMetadata {
    for *self.questions {
        if it.card == card return it;
    }

    return null;
}

session_find_or_add :: (self: *Session, card: Card) -> *QuestionMetadata {
    existing_question := session_find(self.*, card);
    if existing_question return existing_question;

    question := array_add(*self.questions);
    question.card = card;
    return question;
}

session_has_card :: (self: Session, card: Card) -> bool {
    return session_find(self, card) != null;
}

session_has_overdue :: (self: Session) -> bool {
    now := current_time_consensus();

    for self.questions {
        if it.reask <= now return true;
    }

    return false;
}

session_get_overdue :: (self: Session) -> [..] QuestionMetadata {
    due: [..] QuestionMetadata;
    now := current_time_consensus();

    for self.questions {
        if it.reask <= now {
            array_add(*due, it);
        }
    }

    return due;
}

session_most_overdue :: (self: Session) -> QuestionMetadata, bool {
    now := current_time_consensus();
    most_overdue: *QuestionMetadata;

    for *self.questions {
        if it.reask > now continue;
        if most_overdue && most_overdue.reask <= it.reask continue;
        most_overdue = it;
    }

    if !most_overdue {
        empty_metadata: QuestionMetadata;
        return empty_metadata, false;
    }

    return most_overdue.*, true;
}

question_rate :: (question: *QuestionMetadata, rating: Rating, now: Apollo_Time) {
    question.time = now;
    question.rating = rating;

    if question.graduated {
        question_rate_graduated(question, rating, now);
    } else {
        question_rate_learning(question, rating, now);
    }
}

session_path_for_deck :: (cards_path: string) -> string {
    return sprint("%.session.json", path_strip_extension(cards_path));
}

#scope_file

question_rate_learning :: (question: *QuestionMetadata, rating: Rating, now: Apollo_Time) {
    if #complete rating == {
        case .AGAIN;
            question.good_count = 0;
            question.reask = now + minutes_to_apollo(1);
        case .EASY;
            question_schedule_days(question, EASY_GRADUATION_DAYS, now);
        case .GOOD;
            question.good_count += 1;
            if question.good_count >= REQUIRED_GOOD_COUNT {
                question_schedule_days(question, GOOD_GRADUATION_DAYS, now);
            } else {
                question.reask = now + minutes_to_apollo(10);
            }
        case .HARD;
            question.reask = now + minutes_to_apollo(6);
    }
}

question_rate_graduated :: (question: *QuestionMetadata, rating: Rating, now: Apollo_Time) {
    if #complete rating == {
        case .AGAIN;
            question.graduated = false;
            question.good_count = 0;
            question.interval_days = 0;
            question.reask = now + minutes_to_apollo(1);
        case .EASY;
            question_schedule_days(question, question.interval_days * 3, now);
        case .GOOD;
            question_schedule_days(question, question.interval_days * 2, now);
        case .HARD;
            question_schedule_days(question, question.interval_days, now);
    }
}

question_schedule_days :: (question: *QuestionMetadata, days: s64, now: Apollo_Time) {
    question.graduated = true;
    question.interval_days = min(days, MAXIMUM_INTERVAL_DAYS);
    question.reask = now + days_to_apollo(question.interval_days);
}
