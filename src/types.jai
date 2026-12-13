Card :: struct {
    question: string;
    answer: string;
}

Cards :: struct {
    cards: [..] Card;
}

Rating :: enum {
    AGAIN;
    EASY;
    GOOD;
    HARD;
}

QuestionMetadata :: struct {
    card: Card;
    time: Apollo_Time;
    reask: Apollo_Time;
    rating: Rating;

    graduated: bool;
    good_count: s64;
    interval_days: s64;
}
