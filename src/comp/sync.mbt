// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// DECSET 2026 synchronized output begin sequence.
pub let sync_begin : String = "\u{1b}[?2026h"

///|
/// DECSET 2026 synchronized output end sequence.
pub let sync_end : String = "\u{1b}[?2026l"

///|
/// Emit a DECSCUSR cursor shape sequence (`0` default, `1/2` block,
/// `3/4` underline, `5/6` bar).
pub fn cursor_shape(shape : Int32) -> String {
  let clamped = if shape < 0 { 0 } else if shape > 6 { 6 } else { shape }
  "\u{1b}[" + clamped.to_string() + " q"
}

///|
/// Wrap an encoded terminal payload in DEC 2026 synchronized output markers.
pub fn wrap_sync(body : String) -> String {
  if body.is_empty() {
    return ""
  }
  sync_begin + body + sync_end
}

///|
/// Encode differential `spans` inside a DEC 2026 atomic frame transaction:
/// begin sync -> hide cursor -> write minimal spans -> restore caret and
/// DECSCUSR shape -> show cursor (when requested) -> end sync.
pub fn encode_sync(
  spans : Array[Span],
  base : @style.Style,
  cursor? : (Int32, Int32),
  cursor_style~ : Int32 = 0,
  show_caret~ : Bool = true,
) -> String {
  if spans.length() == 0 && cursor is None {
    return ""
  }
  let out = StringBuilder()
  out.write_string(sync_begin)
  out.write_string(show_cursor(false))
  if spans.length() > 0 {
    out.write_string(encode(spans, base))
  }
  match cursor {
    Some((y, x)) => {
      out.write_string(cursor_to(y, x))
      out.write_string(cursor_shape(cursor_style))
    }
    None => ()
  }
  if show_caret {
    out.write_string(show_cursor(true))
  }
  out.write_string(sync_end)
  out.to_string()
}
