// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Terminal viewport mode: full alternate screen or inline scrolling region.
#derive(Eq, Debug)
pub(all) enum ViewportMode {
  Fullscreen
  Inline(Int32)
}

///|
pub extend ViewportMode with Eq::{equal, not_equal}

///|
pub extend ViewportMode with Debug::{to_repr}

///|
/// Returns true when the viewport stays inline without alternate screen.
pub fn ViewportMode::is_inline(self : ViewportMode) -> Bool {
  match self {
    Fullscreen => false
    Inline(_) => true
  }
}

///|
/// Effective inline row height, clamped to at least 1 row.
pub fn ViewportMode::inline_rows(
  self : ViewportMode,
  screen_rows : Int32,
) -> Int32 {
  match self {
    Fullscreen => screen_rows
    Inline(n) =>
      if n < 1 {
        1
      } else if n > screen_rows {
        screen_rows
      } else {
        n
      }
  }
}

///|
/// Queue a persistent history line to be emitted above an inline viewport.
pub fn println_above_format(line : @strip.Strip) -> String {
  let buf = StringBuilder()
  buf.write_string("\u{1b}[2K\r")
  for seg in line.segs {
    buf.write_string(seg.text)
  }
  buf.write_string("\r\n")
  buf.to_string()
}
