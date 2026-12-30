// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "quantize degrades colours across all capability tiers" {
  let c = @style.Colour::rgb(200, 100, 50)
  assert_eq(c.quantize(@style.ColorDepth::TrueColor), c)
  match c.quantize(@style.ColorDepth::Ansi256) {
    @style.Colour::Ansi256(code) => assert_true(code >= 16 && code < 256)
    _ => fail("expected Ansi256")
  }
  match c.quantize(@style.ColorDepth::Ansi16) {
    @style.Colour::Ansi(code) => assert_true(code >= 0 && code < 16)
    _ => fail("expected Ansi16")
  }
  assert_eq(c.quantize(@style.ColorDepth::NoColor), @style.Colour::Default)
}

///|
test "quantize_color handles Oklch, achromatic grey and current()" {
  assert_eq(
    @style.quantize_color(
      @moonrgba.Color::current(),
      @style.ColorDepth::Ansi256,
    ),
    @style.Colour::Default,
  )
  let vivid = @moonrgba.Color::oklch(0.65, 0.22, 30.0)
  assert_eq(
    @style.quantize_color(vivid, @style.ColorDepth::NoColor),
    @style.Colour::Default,
  )
  match @style.quantize_color(vivid, @style.ColorDepth::Ansi256) {
    @style.Colour::Ansi256(code) => assert_true(code >= 16 && code < 256)
    _ => fail("expected Ansi256 for oklch color")
  }
  match @style.quantize_color(vivid, @style.ColorDepth::Ansi16) {
    @style.Colour::Ansi(code) => assert_true(code >= 0 && code < 16)
    _ => fail("expected Ansi16 for oklch color")
  }
  // Achromatic grey has NaN hue in Oklch; must map to a mid-grey slot.
  let grey = @moonrgba.Color::rgb(128, 128, 128)
  match @style.quantize_color(grey, @style.ColorDepth::Ansi256) {
    @style.Colour::Ansi256(code) => {
      let (r, g, b) = @style.Colour::Ansi256(code).to_rgb().unwrap()
      assert_eq(r, g)
      assert_eq(g, b)
      assert_true(r >= 100 && r <= 160)
    }
    _ => fail("expected grey Ansi256")
  }
  // Saturated red stays red-dominant under both Ansi256 and Ansi16 quantization.
  let pure_red = @moonrgba.Color::rgb(255, 0, 0)
  match @style.quantize_color(pure_red, @style.ColorDepth::Ansi256) {
    @style.Colour::Ansi256(code) => {
      let (r, g, b) = @style.Colour::Ansi256(code).to_rgb().unwrap()
      assert_true(r > 200 && g < 50 && b < 50)
    }
    _ => fail("expected red Ansi256")
  }
  match @style.quantize_color(pure_red, @style.ColorDepth::Ansi16) {
    @style.Colour::Ansi(code) => {
      let (r, g, b) = @style.Colour::Ansi(code).to_rgb().unwrap()
      assert_true(r > 200 && g < 50 && b < 50)
    }
    _ => fail("expected red Ansi16")
  }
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
