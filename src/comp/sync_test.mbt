// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "encode_sync wraps spans in DEC 2026 with cursor hide/restore and DECSCUSR" {
  let spans : Array[@comp.Span] = [
    { y: 1, x: 2, line: @strip.Strip::of("hi", @style.default), },
  ]
  let out = @comp.encode_sync(
    spans,
    @style.default,
    cursor=(1, 4),
    cursor_style=5,
  )
  assert_true(out.has_prefix(@comp.sync_begin))
  assert_true(out.has_suffix(@comp.sync_end))
  assert_true(out.contains("\u{1b}[?25l"))
  assert_true(out.contains("\u{1b}[?25h"))
  assert_true(out.contains("\u{1b}[2;5H"))
  assert_true(out.contains("\u{1b}[5 q"))
  assert_true(out.contains("hi"))
}

///|
test "encode_sync returns empty for empty frame without cursor" {
  assert_eq(@comp.encode_sync([], @style.default), "")
  assert_eq(@comp.wrap_sync(""), "")
  assert_eq(@comp.cursor_shape(99), "\u{1b}[6 q")
  assert_eq(@comp.cursor_shape(-5), "\u{1b}[0 q")
}
