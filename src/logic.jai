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

session_upsert :: (self: *Session, meta: QuestionMetadata) {
    for *self.questions {
        if it.card == meta.card {
            it.* = meta;
            return;
        }
    }

    array_add(*self.questions, meta);
}

session_has_card :: (self: Session, card: Card) -> bool {
    for self.questions {
        if it.card == card return true;
    }

    return false;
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
