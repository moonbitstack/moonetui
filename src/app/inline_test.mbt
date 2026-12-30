// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "viewport mode inline clamping and println above formatting" {
  let full = @app.ViewportMode::Fullscreen
  assert_false(full.is_inline())
  assert_eq(full.inline_rows(24), 24)
  let inline = @app.ViewportMode::Inline(6)
  assert_true(inline.is_inline())
  assert_eq(inline.inline_rows(24), 6)
  assert_eq(inline.inline_rows(4), 4)
  assert_eq(@app.ViewportMode::Inline(0).inline_rows(10), 1)
  let formatted = @app.println_above_format(
    @strip.Strip::of("done", @style.default),
  )
  assert_true(formatted.contains("done"))
  assert_true(formatted.has_suffix("\r\n"))
}
