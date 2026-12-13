Session :: struct {
    questions: [..] QuestionMetadata;
}

session_create :: () -> Session {
    session: Session;
    return session;
}

// todo: persist to disk!
session_destroy :: (session: *Session) {
    array_free(session.questions);
}

session_save_to_disk :: (session: Session, path: string) -> bool {
    session_str := json_write_string(session);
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
        session := session_create();
        return false, session;
    }

    return true, session;
}

session_add_metadata :: (self: *Session, question: QuestionMetadata) {
     array_add(*self.questions, question);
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

get_next_appearence_from_rating :: (rating: Rating, now: Apollo_Time) -> Apollo_Time {
    if #complete rating == {
        case .AGAIN;
            return now + minutes_to_apollo(1);
        case .EASY;
            //todo: graduate
            return now + days_to_apollo(4);
        case .GOOD;
            //todo: track 2 good = graduate
            return now + minutes_to_apollo(10);
        case .HARD;
            return now + minutes_to_apollo(6);
    }
}
