CARD_WIDTH        :: 560.0;
CARD_ASPECT_RATIO :: 3.0 / 5.0;
CARD_PADDING      :: 28.0;
CARD_ROUNDING     :: 14.0;

TEXT_BACKDROP_PADDING  :: 12.0;
TEXT_BACKDROP_ROUNDING :: 8.0;
TEXT_BACKDROP_OPACITY  :: 0.85;

FONT_SIZE_SMALL   :: 14.0;
FONT_SIZE_BODY    :: 18.0;
FONT_SIZE_HEADING :: 28.0;

COLOR_BACKGROUND     :: #run color_from_hex(0x0E0E0E);
COLOR_SURFACE        :: #run color_from_hex(0x161616);
COLOR_SURFACE_RAISED :: #run color_from_hex(0x1E1E1E);
COLOR_SURFACE_HOVER  :: #run color_from_hex(0x282828);
COLOR_SURFACE_ACTIVE :: #run color_from_hex(0x323232);
COLOR_BORDER         :: #run color_from_hex(0x2C2C2C);
COLOR_TEXT           :: #run color_from_hex(0xEDEDED);
COLOR_TEXT_DIM       :: #run color_from_hex(0x8C8C8C);
COLOR_TEXT_FAINT     :: #run color_from_hex(0x5A5A5A);
COLOR_PRIMARY        :: #run color_from_hex(0xEDEDED);
COLOR_PRIMARY_HOVER  :: #run color_from_hex(0xFFFFFF);
COLOR_PRIMARY_ACTIVE :: #run color_from_hex(0xCFCFCF);

Fonts :: struct {
    small: *ImGui.ImFont;
    body: *ImGui.ImFont;
    body_bold: *ImGui.ImFont;
    heading: *ImGui.ImFont;
}

fonts: Fonts;
ui_scale: float = 1;

Rating_Option :: struct {
    rating: Rating;
    title: string;
    key: ImGui.Key;
    key_label: string;
}

RATING_OPTIONS :: Rating_Option.[
    .{.EASY,  "Easy",  ._1, "1"},
    .{.GOOD,  "Good",  ._2, "2"},
    .{.HARD,  "Hard",  ._3, "3"},
    .{.AGAIN, "Again", ._4, "4"},
];

Display_Scale :: struct {
    content: float = 1;
    pixel: float = 1;
}

operator == :: (a: Display_Scale, b: Display_Scale) -> bool {
    return a.content == b.content && a.pixel == b.pixel;
}

ui_apply_scale :: (scale: Display_Scale) {
    ui_scale = scale.content;
    apply_theme(scale.content);
    load_fonts(scale);
}

ui_draw :: (review: *Review) {
    viewport := ImGui.GetMainViewport();
    ImGui.SetNextWindowPos(viewport.WorkPos);
    ImGui.SetNextWindowSize(viewport.WorkSize);

    window_flags := ImGui.WindowFlags.NoDecoration | .NoMove | .NoSavedSettings | .NoBringToFrontOnFocus;
    ImGui.Begin("QAI", null, window_flags);
    defer ImGui.End();

    column_width := min(ImGui.GetContentRegionAvail().x, scaled(CARD_WIDTH));
    ImGui.SetCursorPosX((ImGui.GetWindowWidth() - column_width) * 0.5);
    ImGui.BeginChild("column", .{column_width, 0}, false, .NoBackground | .NoScrollbar);
    defer ImGui.EndChild();

    draw_header(review);

    stage_height := *measured_stage_heights[review.stage];
    vertical_offset := max((ImGui.GetContentRegionAvail().y - stage_height.*) * 0.5, 0);
    ImGui.SetCursorPosY(floor(ImGui.GetCursorPosY() + vertical_offset));
    stage_top := ImGui.GetCursorPosY();

    if !review.cards.count {
        draw_message("No cards", "This deck is empty.");
    } else if review.stage == {
        case .ANSWERING; draw_answering(review);
        case .REVEALED;  draw_revealed(review);
        case .WAITING;   draw_message("All caught up", "Nothing is due right now.");
    }

    stage_height.* = ImGui.GetCursorPosY() - ImGui.GetStyle().ItemSpacing.y - stage_top;

    if review.save_failed draw_save_error();
}

#scope_file

default_style: ImGui.Style;
default_style_saved: bool;
measured_stage_heights: [#run enum_highest_value(Review_Stage) + 1] float;

apply_theme :: (scale: float) {
    style := ImGui.GetStyle();
    if !default_style_saved {
        default_style = style.*;
        default_style_saved = true;
    }
    style.* = default_style;

    style.WindowPadding = .{32, 28};
    style.WindowBorderSize = 0;
    style.ChildRounding = 10;
    style.ChildBorderSize = 1;
    style.FramePadding = .{14, 11};
    style.FrameRounding = 8;
    style.FrameBorderSize = 1;
    style.ItemSpacing = .{10, 12};
    style.ScrollbarSize = 10;
    style.ScrollbarRounding = 8;
    style.ScaleAllSizes(style, scale);

    using ImGui.Col;
    style.Colors[Text]                 = COLOR_TEXT;
    style.Colors[TextDisabled]         = COLOR_TEXT_DIM;
    style.Colors[WindowBg]             = COLOR_BACKGROUND;
    style.Colors[ChildBg]              = COLOR_SURFACE;
    style.Colors[PopupBg]              = COLOR_SURFACE;
    style.Colors[Border]               = COLOR_BORDER;
    style.Colors[FrameBg]              = COLOR_SURFACE;
    style.Colors[FrameBgHovered]       = COLOR_SURFACE_RAISED;
    style.Colors[FrameBgActive]        = COLOR_SURFACE_RAISED;
    style.Colors[Button]               = COLOR_PRIMARY;
    style.Colors[ButtonHovered]        = COLOR_PRIMARY_HOVER;
    style.Colors[ButtonActive]         = COLOR_PRIMARY_ACTIVE;
    style.Colors[PlotHistogram]        = COLOR_TEXT_DIM;
    style.Colors[PlotHistogramHovered] = COLOR_TEXT_DIM;
    style.Colors[TextSelectedBg]       = COLOR_SURFACE_ACTIVE;
    style.Colors[NavHighlight]         = COLOR_TEXT_DIM;
    style.Colors[ScrollbarBg]          = COLOR_BACKGROUND;
    style.Colors[ScrollbarGrab]        = COLOR_SURFACE_HOVER;
}

load_fonts :: (scale: Display_Scale) {
    io := ImGui.GetIO();
    io.Fonts.Clear(io.Fonts);

    raster_scale := scale.content * scale.pixel;
    for PLATFORM_FONT_CANDIDATES {
        if !file_exists(it.regular) continue;

        regular := temp_c_string(it.regular);
        bold := temp_c_string(ifx file_exists(it.bold) then it.bold else it.regular);
        fonts.body      = io.Fonts.AddFontFromFileTTF(io.Fonts, regular, FONT_SIZE_BODY * raster_scale);
        fonts.small     = io.Fonts.AddFontFromFileTTF(io.Fonts, regular, FONT_SIZE_SMALL * raster_scale);
        fonts.body_bold = io.Fonts.AddFontFromFileTTF(io.Fonts, bold, FONT_SIZE_BODY * raster_scale);
        fonts.heading   = io.Fonts.AddFontFromFileTTF(io.Fonts, bold, FONT_SIZE_HEADING * raster_scale);
        io.FontGlobalScale = 1 / scale.pixel;
        return;
    }

    print("No system font found, falling back to the built-in ImGui font.\n");
    fonts.body      = io.Fonts.AddFontDefault(io.Fonts);
    fonts.small     = fonts.body;
    fonts.body_bold = fonts.body;
    fonts.heading   = fonts.body;
    io.FontGlobalScale = scale.content;
}

draw_header :: (review: *Review) {
    ImGui.PushFont(fonts.body_bold);
    ImGui.TextUnformatted("QAI");
    ImGui.PopFont();

    statistics := review_statistics(review);
    summary := tprint("% due  --  % new", statistics.due_count, statistics.new_count);

    ImGui.PushFont(fonts.body);
    ImGui.SameLine(ImGui.GetContentRegionMax().x - ImGui.CalcTextSize(summary).x);
    ImGui.TextColored(COLOR_TEXT_DIM, "%", summary);
    ImGui.PopFont();

    seen_count := review.cards.count - statistics.new_count;
    fraction := ifx review.cards.count then cast(float) seen_count / review.cards.count else 0;

    ImGui.PushStyleVar(.FrameBorderSize, 0);
    ImGui.PushStyleColor(.FrameBg, COLOR_SURFACE_RAISED);
    ImGui.ProgressBar(fraction, .{-FLOAT32_MIN, scaled(3)}, "");
    ImGui.PopStyleColor();
    ImGui.PopStyleVar();
}

draw_answering :: (review: *Review) {
    draw_flashcard(review_card_art(review), "QUESTION", "", review.current_card.question);

    ImGui.PushFont(fonts.body);
    defer ImGui.PopFont();

    if review.focus_answer_input {
        ImGui.SetKeyboardFocusHere();
        review.focus_answer_input = false;
    }

    ImGui.SetNextItemWidth(-FLOAT32_MIN);
    submitted := ImGui.InputTextWithHint("##answer", "Your answer", review.answer_buffer.data, review.answer_buffer.count, .EnterReturnsTrue);

    ImGui.PushStyleVar(.FrameBorderSize, 0);
    ImGui.PushStyleColor(.Text, COLOR_BACKGROUND);
    ImGui.PushFont(fonts.body_bold);
    show_clicked := ImGui.Button("Show answer", .{-FLOAT32_MIN, 0});
    ImGui.PopFont();
    ImGui.PopStyleColor();
    ImGui.PopStyleVar();

    if submitted || show_clicked review_reveal(review);
}

draw_revealed :: (review: *Review) {
    draw_flashcard(review_card_art(review), "ANSWER", review.current_card.question, review.current_card.answer);

    typed_answer := review_typed_answer(review);
    if typed_answer draw_centered_text(fonts.body, tprint("You said: %", typed_answer), COLOR_TEXT_DIM);

    draw_rating_buttons(review);
}

draw_rating_buttons :: (review: *Review) {
    spacing := ImGui.GetStyle().ItemSpacing.x;
    button_width := (ImGui.GetContentRegionAvail().x - spacing * (RATING_OPTIONS.count - 1)) / RATING_OPTIONS.count;
    keyboard_free := !ImGui.GetIO().WantTextInput;

    for RATING_OPTIONS {
        if it_index > 0 ImGui.SameLine();

        clicked := rating_button(it, .{button_width, scaled(56)});
        pressed := keyboard_free && ImGui.IsKeyPressed(it.key, false);
        if clicked || pressed {
            review_rate(review, it.rating);
            return;
        }
    }
}

rating_button :: (option: Rating_Option, size: ImGui.ImVec2) -> bool {
    clicked := ImGui.InvisibleButton(temp_c_string(option.title), size);
    hovered := ImGui.IsItemHovered();
    held := ImGui.IsItemActive();
    if hovered ImGui.SetMouseCursor(.Hand);

    minimum := ImGui.GetItemRectMin();
    maximum := ImGui.GetItemRectMax();
    fill := ifx held then COLOR_SURFACE_ACTIVE else ifx hovered then COLOR_SURFACE_HOVER else COLOR_SURFACE;

    draw_list := ImGui.GetWindowDrawList();
    rounding := ImGui.GetStyle().FrameRounding;
    draw_list.AddRectFilled(draw_list, minimum, maximum, ImGui.GetColorU32(fill), rounding);
    draw_list.AddRect(draw_list, minimum, maximum, ImGui.GetColorU32(COLOR_BORDER), rounding);

    title_size := text_size(fonts.body, option.title);
    title_position := ImGui.ImVec2.{
        floor(minimum.x + (size.x - title_size.x) * 0.5),
        floor(minimum.y + (size.y - title_size.y) * 0.5),
    };
    key_position := ImGui.ImVec2.{minimum.x + scaled(10), minimum.y + scaled(6)};

    draw_list.AddText(draw_list, fonts.body, font_size(fonts.body), title_position, ImGui.GetColorU32(COLOR_TEXT), option.title);
    draw_list.AddText(draw_list, fonts.small, font_size(fonts.small), key_position, ImGui.GetColorU32(COLOR_TEXT_FAINT), option.key_label);

    return clicked;
}

draw_flashcard :: (art: Card_Art, label: string, caption: string, text: string) {
    width := ImGui.GetContentRegionAvail().x;
    padding := scaled(CARD_PADDING);
    inner_width := width - padding * 2;
    line_gap := scaled(10);

    label_height := font_size(fonts.small);
    text_lines := wrap_lines(fonts.heading, text, inner_width);
    caption_lines := wrap_lines(fonts.body, caption, inner_width);

    text_height := text_lines.count * font_size(fonts.heading);
    caption_height := caption_lines.count * font_size(fonts.body);
    block_height := text_height;
    if caption_lines.count block_height += caption_height + line_gap;

    minimum_height := padding * 2 + label_height + line_gap + block_height;
    height := floor(max(width * CARD_ASPECT_RATIO, minimum_height));

    ImGui.Dummy(.{width, height});
    minimum := ImGui.GetItemRectMin();
    maximum := ImGui.GetItemRectMax();

    draw_list := ImGui.GetWindowDrawList();
    rounding := scaled(CARD_ROUNDING);
    draw_list.AddRectFilled(draw_list, minimum, maximum, ImGui.GetColorU32(COLOR_SURFACE), rounding);
    texture := card_art_texture(art);
    if texture draw_list.AddImageRounded(draw_list, xx texture, minimum, maximum, .{0, 0}, .{1, 1}, ImGui.GetColorU32(.{1, 1, 1, 1}), rounding);
    draw_list.AddRect(draw_list, minimum, maximum, ImGui.GetColorU32(COLOR_BORDER), rounding);

    label_position := ImGui.ImVec2.{minimum.x + padding, minimum.y + padding};
    draw_text_backdrop(draw_list, label_position, text_size(fonts.small, label), scaled(TEXT_BACKDROP_PADDING * 0.5));
    draw_list.AddText(draw_list, fonts.small, font_size(fonts.small), label_position, ImGui.GetColorU32(COLOR_TEXT_DIM), label);

    block_minimum_top := minimum.y + padding + label_height + line_gap;
    block_top := max(minimum.y + (height - block_height) * 0.5, block_minimum_top);
    block_width := max(widest_line(fonts.heading, text_lines), widest_line(fonts.body, caption_lines));
    block_position := ImGui.ImVec2.{minimum.x + (width - block_width) * 0.5, block_top};
    draw_text_backdrop(draw_list, block_position, .{block_width, block_height}, scaled(TEXT_BACKDROP_PADDING));

    if caption_lines.count {
        draw_centered_lines(draw_list, fonts.body, caption_lines, minimum.x, width, block_top, COLOR_TEXT_DIM);
        block_top += caption_height + line_gap;
    }
    draw_centered_lines(draw_list, fonts.heading, text_lines, minimum.x, width, block_top, COLOR_TEXT);
}

draw_text_backdrop :: (draw_list: *ImGui.ImDrawList, position: ImGui.ImVec2, size: ImGui.ImVec2, padding: float) {
    color := COLOR_BACKGROUND;
    color.w = TEXT_BACKDROP_OPACITY;

    minimum := ImGui.ImVec2.{floor(position.x - padding), floor(position.y - padding)};
    maximum := ImGui.ImVec2.{floor(position.x + size.x + padding), floor(position.y + size.y + padding)};
    draw_list.AddRectFilled(draw_list, minimum, maximum, ImGui.GetColorU32(color), scaled(TEXT_BACKDROP_ROUNDING));
}

widest_line :: (font: *ImGui.ImFont, lines: [] string) -> float {
    widest: float;
    for lines widest = max(widest, font.CalcTextSizeA(font, font_size(font), FLOAT32_MAX, 0, it).x);
    return widest;
}

draw_centered_lines :: (draw_list: *ImGui.ImDrawList, font: *ImGui.ImFont, lines: [] string, left: float, width: float, top: float, color: ImGui.ImVec4) {
    size := font_size(font);
    color_value := ImGui.GetColorU32(color);

    for lines {
        line_width := font.CalcTextSizeA(font, size, FLOAT32_MAX, 0, it).x;
        position := ImGui.ImVec2.{floor(left + (width - line_width) * 0.5), floor(top + it_index * size)};
        draw_list.AddText(draw_list, font, size, position, color_value, it);
    }
}

wrap_lines :: (font: *ImGui.ImFont, text: string, wrap_width: float) -> [] string {
    lines: [..] string;
    lines.allocator = temp;

    scale := font_size(font) / font.FontSize;
    remaining := text;
    while remaining.count > 0 {
        wrap_end := font.CalcWordWrapPositionA(font, scale, remaining, wrap_width);
        line_length := max(wrap_end - remaining.data, 1);
        array_add(*lines, trim_right(slice(remaining, 0, line_length)));

        advance(*remaining, line_length);
        remaining = trim_left(remaining, " \t");
        if remaining.count > 0 && remaining[0] == #char "\n" advance(*remaining, 1);
    }

    return lines;
}

draw_message :: (title: string, detail: string) {
    draw_centered_text(fonts.heading, title, COLOR_TEXT);
    draw_centered_text(fonts.body, detail, COLOR_TEXT_DIM);
}

draw_centered_text :: (font: *ImGui.ImFont, text: string, color: ImGui.ImVec4) {
    width := text_size(font, text).x;
    ImGui.SetCursorPosX(floor(max((ImGui.GetContentRegionAvail().x - width) * 0.5, 0)));

    ImGui.PushFont(font);
    ImGui.TextColored(color, "%", text);
    ImGui.PopFont();
}

draw_save_error :: () {
    ImGui.PushFont(fonts.small);
    defer ImGui.PopFont();

    error_y := ImGui.GetWindowHeight() - ImGui.GetTextLineHeight();
    if ImGui.GetCursorPosY() < error_y ImGui.SetCursorPosY(error_y);
    ImGui.TextColored(COLOR_TEXT_DIM, "Could not save progress.");
}

scaled :: (value: float) -> float {
    return value * ui_scale;
}

font_size :: (font: *ImGui.ImFont) -> float {
    return font.FontSize * ImGui.GetIO().FontGlobalScale;
}

text_size :: (font: *ImGui.ImFont, text: string, wrap_width: float = -1) -> ImGui.ImVec2 {
    ImGui.PushFont(font);
    defer ImGui.PopFont();
    return ImGui.CalcTextSize(text, false, wrap_width);
}

color_from_hex :: (hex: u32) -> ImGui.ImVec4 {
    red   := cast(float) ((hex >> 16) & 0xFF) / 255.0;
    green := cast(float) ((hex >> 8) & 0xFF) / 255.0;
    blue  := cast(float) (hex & 0xFF) / 255.0;
    return .{red, green, blue, 1};
}
