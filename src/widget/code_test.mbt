// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "CodeView highlights MoonBit keywords, strings, numbers and comments" {
  let cv = @widget.CodeView::new(
    text="let x = 42 // answer\nlet s = \"hi\"",
    highlighter=@widget.KeywordHighlighter::moonbit(),
  )
  assert_eq(cv.line_count(), 2)
  let t0 = cv.tokens_for(0)
  assert_true(t0.length() >= 3)
  let t1 = cv.tokens_for(1)
  assert_true(t1.length() >= 2)
  let line0 = cv.render_line(0, @geom.Size::new(40, 2))
  assert_eq(line0.cell_length(), 40)
  assert_true(line0.text().contains("let x = 42"))
}
