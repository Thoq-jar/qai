Card_Art :: enum {
    AGAIN :: cast(int) Rating.AGAIN;
    EASY  :: cast(int) Rating.EASY;
    GOOD  :: cast(int) Rating.GOOD;
    HARD  :: cast(int) Rating.HARD;
    NEW;
}

card_art_load :: () {
    for CARD_ART_IMAGES card_art_textures[it.art] = create_image_texture(it.png);
}

card_art_unload :: () {
    glDeleteTextures(card_art_textures.count, card_art_textures.data);
}

card_art_texture :: (art: Card_Art) -> GLuint {
    return card_art_textures[art];
}

card_art_for_rating :: (rating: Rating) -> Card_Art {
    return cast(Card_Art) rating;
}

#scope_file

Card_Art_Image :: struct {
    art: Card_Art;
    png: string;
}

CARD_ART_IMAGES :: Card_Art_Image.[
    .{.NEW,   NEW_CARD},
    .{.EASY,  EASY_CARD},
    .{.GOOD,  GOOD_CARD},
    .{.HARD,  HARD_CARD},
    .{.AGAIN, AGAIN_CARD},
];

EASY_CARD  :: #run,stallable embed_file("art/render/easy-card.png");
GOOD_CARD  :: #run,stallable embed_file("art/render/good-card.png");
HARD_CARD  :: #run,stallable embed_file("art/render/hard-card.png");
AGAIN_CARD :: #run,stallable embed_file("art/render/again-card.png");
NEW_CARD   :: #run,stallable embed_file("art/render/new-card.png");

card_art_textures: [#run enum_highest_value(Card_Art) + 1] GLuint;

create_image_texture :: (png: string) -> GLuint {
    width, height, channel_count: s32;
    pixels := stbi_load_from_memory(png.data, xx png.count, *width, *height, *channel_count, 4);
    if !pixels {
        print("Could not decode card art: %\n", to_string(stbi_failure_reason()));
        return 0;
    }
    defer stbi_image_free(pixels);

    texture: GLuint;
    glGenTextures(1, *texture);
    glBindTexture(GL_TEXTURE_2D, texture);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
    glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA8, xx width, xx height, 0, GL_RGBA, GL_UNSIGNED_BYTE, pixels);
    return texture;
}
