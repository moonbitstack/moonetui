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
  assert_eq(
    @style.Colour::from_rgba(@moonrgba.Color::current()),
    @style.Colour::Default,
  )
  assert_true(@style.Colour::Default.to_color().is_current())
}

///|
test "Style bridges @moonrgba.Color carriers" {
  let fg = @moonrgba.Color::rgb(120, 200, 255)
  let bg = @moonrgba.Color::rgb(10, 20, 30)
  let st = @style.Style::from_rgba(fg~, bg~, bold=true)
  assert_eq(st.fg_color().rgb8(), (120, 200, 255))
  assert_eq(st.bg_color().rgb8(), (10, 20, 30))
  assert_true(st.attrs.bold)
  let updated = st
    .with_fg_color(@moonrgba.Color::current())
    .with_bg_color(@moonrgba.Color::rgb(40, 50, 60))
  assert_eq(updated.fg, @style.Colour::Default)
  assert_true(updated.fg_color().is_current())
  assert_eq(updated.bg_color().rgb8(), (40, 50, 60))
  assert_true(@style.palette.color(@style.Colour::Default).is_current())
  assert_eq(
    @style.palette.color(@style.red).rgb8(),
    @style.palette.rgb(@style.red).unwrap(),
  )
}
