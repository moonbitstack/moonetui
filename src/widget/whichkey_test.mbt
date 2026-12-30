// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "WhichKey opens on prefix, filters candidates, and fires leaf chord" {
  let wk = @widget.WhichKey::new()
  wk.register(["Space", "f", "s"], "Save file", group="file")
  wk.register(["Space", "f", "o"], "Open file", group="file")
  wk.register(["Space", "q"], "Quit", group="app")
  assert_eq(wk.is_open(), false)
  assert_eq(wk.press("Space"), None)
  assert_eq(wk.is_open(), true)
  assert_eq(wk.candidates().length(), 3)
  assert_eq(wk.press("f"), None)
  assert_eq(wk.candidates().length(), 2)
  let line = wk.render_line(0, @geom.Size::new(40, 4))
  assert_true(line.text().contains("Space f"))
  assert_eq(wk.press("s"), Some("Save file"))
  assert_eq(wk.is_open(), false)
}
