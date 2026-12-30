// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn vkey(ch : Int32) -> @event.Key {
  @event.Key::char(ch)
}

///|
test "VimEditor executes 3dw count delete-word" {
  let ed = @widget.VimEditor::new(text="one two three four five")
  assert_eq(ed.mode_label(), "NORMAL")
  assert_true(ed.feed(vkey(51))) // '3'
  assert_true(ed.feed(vkey(0x64))) // 'd'
  assert_true(ed.feed(vkey(0x77))) // 'w'
  assert_eq(ed.text(), "four five")
  assert_true(ed.feed(vkey(0x75))) // 'u'
  assert_eq(ed.text(), "one two three four five")
}

///|
test "VimEditor executes Vj>u visual line indent and undo" {
  let ed = @widget.VimEditor::new(text="a\nb\nc", indent_width=2)
  assert_true(ed.feed(vkey(0x56))) // 'V'
  assert_eq(ed.state(), @widget.VisualLine)
  assert_true(ed.feed(vkey(0x6A))) // 'j'
  assert_true(ed.feed(vkey(0x3E))) // '>'
  assert_eq(ed.text(), "  a\n  b\nc")
  assert_eq(ed.state(), @widget.Normal)
  assert_true(ed.feed(vkey(0x75))) // 'u'
  assert_eq(ed.text(), "a\nb\nc")
}

///|
test "VimEditor supports ciw, yy, p, gg, G" {
  let ed = @widget.VimEditor::new(text="hello world\nsecond line")
  assert_true(ed.feed(vkey(0x63))) // 'c'
  assert_true(ed.feed(vkey(0x69))) // 'i'
  assert_true(ed.feed(vkey(0x77))) // 'w'
  assert_eq(ed.state(), @widget.Insert)
  assert_true(ed.feed(vkey(0x68))) // 'h'
  assert_true(ed.feed(vkey(0x69))) // 'i'
  assert_true(ed.feed({ code: @event.Escape, mods: @event.none, }))
  assert_eq(ed.text(), "hi world\nsecond line")
  assert_true(ed.feed(vkey(0x79))) // 'y'
  assert_true(ed.feed(vkey(0x79))) // 'y'
  assert_true(ed.feed(vkey(0x47))) // 'G'
  assert_true(ed.feed(vkey(0x70))) // 'p'
  assert_eq(ed.text(), "hi world\nsecond line\nhi world")
  assert_true(ed.feed(vkey(0x67))) // 'g'
  assert_true(ed.feed(vkey(0x67))) // 'g'
  assert_eq(ed.cursor(), (0, 0))
}
