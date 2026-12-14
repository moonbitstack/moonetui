// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "Colour::from_rgba and to_rgba round-trip" {
  let rgba = @moonrgba.Color::rgb(42, 161, 152)
  let c = @style.Colour::from_rgba(rgba)
  assert_eq(c.to_rgb(), Some((42, 161, 152)))
  let back = c.to_rgba().unwrap()
  assert_eq(back.rgb8(), (42, 161, 152))
  assert_true(@style.Colour::Default.to_rgba() is None)
}
