# Fonts

Shipped with the app so it can open with no connection; without them Flutter
fetches each from Google when a character first needs it.

- `Roboto-Regular.woff2`: Roboto v32, as Google Fonts serves it (Latin).
  Apache License 2.0, `LICENSE-Roboto.txt`.
- `Symbols.woff2`: Noto Sans Symbols 2, cut down to U+2600–27BF, ⭐ and 🏆.
  Copyright 2022 The Noto Project Authors. SIL Open Font License, `OFL.txt`.
- `Emoji.woff2`: Noto Color Emoji, cut down to 🔥 and 🎉.
  Copyright 2021 Google Inc. SIL Open Font License, `OFL.txt`.

A new symbol must be in one of these: `test/symbol_fonts_test.dart` checks.
To add one, cut a font down again with fontTools:

    pyftsubset NotoColorEmoji.ttf --unicodes=U+1F525,U+1F389 \
      --flavor=woff2 --output-file=Emoji.woff2
