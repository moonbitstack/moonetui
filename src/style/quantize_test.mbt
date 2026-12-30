// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "quantize degrades colours across all capability tiers" {
  let c = @style.Colour::rgb(200, 100, 50)
  assert_eq(c.quantize(@style.ColorDepth::TrueColor), c)
  match c.quantize(@style.ColorDepth::Ansi256) {
    @style.Colour::Ansi256(_) => ()
    _ => fail("expected Ansi256")
  }
  match c.quantize(@style.ColorDepth::Ansi16) {
    @style.Colour::Ansi(_) => ()
    _ => fail("expected Ansi16")
  }
  assert_eq(c.quantize(@style.ColorDepth::NoColor), @style.Colour::Default)
}

///|
test "style quantize and osc8 hyperlink" {
  let st = @style.Style::new(
    fg=@style.Colour::rgb(10, 20, 30),
    bg=@style.Colour::rgb(40, 50, 60),
    bold=true,
  )
  let q = st.quantize(@style.ColorDepth::NoColor)
  assert_eq(q.fg, @style.Colour::Default)
  assert_eq(q.bg, @style.Colour::Default)
  assert_true(q.attrs.bold)
  let link = @style.osc8_link("https://example.com", "docs")
  assert_true(link.contains("\u{1b}]8;;https://example.com\u{1b}\\docs"))
  assert_eq(@style.osc8_link("", "plain"), "plain")
}
