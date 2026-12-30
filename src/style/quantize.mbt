// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Terminal colour capability tier for automatic graceful degradation.
#derive(Eq, Debug)
pub(all) enum ColorDepth {
  TrueColor
  Ansi256
  Ansi16
  NoColor
}

///|
pub extend ColorDepth with Debug::{to_repr}

///|
pub extend ColorDepth with Eq::{equal, not_equal}

///|
/// Quantize a `Colour` down to the requested terminal colour capability tier.
pub fn Colour::quantize(self : Colour, depth : ColorDepth) -> Colour {
  match depth {
    TrueColor => self
    Ansi256 => self.to_ansi256()
    Ansi16 => self.to_ansi16()
    NoColor => Default
  }
}

///|
/// Quantize foreground and background colours of a `Style` to `depth`.
pub fn Style::quantize(self : Style, depth : ColorDepth) -> Style {
  {
    fg: self.fg.quantize(depth),
    bg: self.bg.quantize(depth),
    attrs: self.attrs,
  }
}

///|
/// Wrap `text` in an OSC 8 clickable terminal hyperlink escape sequence.
pub fn osc8_link(url : String, text : String) -> String {
  if url.is_empty() {
    return text
  }
  "\u{1b}]8;;\{url}\u{1b}\\\{text}\u{1b}]8;;\u{1b}\\"
}
