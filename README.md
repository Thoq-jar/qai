# QAI

A flashcard system in Jai.

The name is Question (because flash card) + Jai.

Also the `cards.json` is just some default testing stuff, not really a part of the project.

## Building

First, setup repo:
```sh
jai first.jai - setup
```

Then build
```sh
jai first.jai - release
```

>[!NOTE]
> It is `- release` (and `- setup`) NOT `-release`

Or for a debug build

```sh
jai first.jai
```

## Usage

Pass a deck to open, it defaults to `cards.json`:
```sh
qai decks/spanish.json
```

Progress is saved next to the deck, e.g. `decks/spanish.session.json`.

## Roadmap

Yeah so no real roadmap other than this is meant to be a GUI app,
just still working on logic before focusing on GUI. -- DONE.

Also want a reason to come back, such as gamification or something? Make learning fun.

Also probably want some form of settings (likely in the UI) for timing and whatnot.

## License

This projects CODE is licensed under the [MIT License](https://opensource.org/license/mit),
see the [LICENSE](LICENSE) for more details.

This projects ARTWORK is licensed under the [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/),
see the [LICENSE-ART](LICENSE-ART) for more details.

> (c) 2026 Thoq
