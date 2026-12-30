// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "tcss parses variables selectors and layout props" {
  let css =
    #|$accent: #33aaff;
    #|/* base panel */
    #|panel.card:focus {
    #|  display: block;
    #|  width: 2fr;
    #|  height: 50%;
    #|  padding: 1 2;
    #|  margin: 0 1 2 3;
    #|  border: round;
    #|  dock: top;
    #|  color: $accent;
    #|  background: #102030;
    #|}
  let sheet = @design.Stylesheet::parse(css)
  assert_eq(sheet.list().length(), 1)
  let picked = sheet.pick("panel", 1, ["card"], true)
  assert_eq(picked.display, Some(@design.Display::Block))
  assert_eq(picked.width, Some(@layout.Extent::Frac(2)))
  assert_eq(picked.height, Some(@layout.Extent::Pct(50)))
  assert_eq(
    picked.padding,
    Some(@geom.Spacing::{ top: 1, right: 2, bottom: 1, left: 2, }),
  )
  assert_eq(
    picked.margin,
    Some(@geom.Spacing::{ top: 0, right: 1, bottom: 2, left: 3, }),
  )
  assert_eq(picked.border, Some(@design.EdgeKind::Round))
  assert_eq(picked.dock, Some(@design.Edge::Top))
  match picked.text {
    Some(st) => {
      assert_eq(st.fg, @style.Colour::rgb(0x33, 0xaa, 0xff))
      assert_eq(st.bg, @style.Colour::rgb(0x10, 0x20, 0x30))
    }
    None => fail("expected text style from tcss")
  }
  let unfocused = sheet.pick("panel", 1, ["card"], false)
  assert_eq(unfocused.border, None)
}

///|
test "tcss rejects unknown properties with line number" {
  let bad = "box {\n  bogus: 1;\n}"
  try {
    ignore(@design.Stylesheet::parse(bad))
    fail("expected UnknownProperty error")
  } catch {
    @design.TcssError::UnknownProperty(line~, name~, ..) => {
      assert_eq(line, 1)
      assert_eq(name, "bogus")
    }
    _ => fail("unexpected error variant")
  }
}
