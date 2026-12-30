// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Editor keybinding mode.
#derive(Eq, Debug)
pub(all) enum EditMode {
  Standard
  Vim
}

///|
pub extend EditMode with Debug::{to_repr}

///|
pub extend EditMode with Eq::{equal, not_equal}

///|
/// Active modal state for `VimEditor`.
#derive(Eq, Debug)
pub(all) enum VimState {
  Normal
  Insert
  Visual
  VisualLine
}

///|
pub extend VimState with Debug::{to_repr}

///|
pub extend VimState with Eq::{equal, not_equal}

///|
/// Short status-line label for the current Vim mode.
pub fn VimState::label(self : VimState) -> String {
  match self {
    Normal => "NORMAL"
    Insert => "INSERT"
    Visual => "VISUAL"
    VisualLine => "V-LINE"
  }
}

///|
/// Modal Vim editing wrapper around `TextArea` with numeric counts, operators,
/// visual line selection, yank/paste and undo/redo.
pub struct VimEditor {
  area : TextArea
  mut state : VimState
  mut count : Int32
  mut pending : String
  mut yank : String
  mut yank_lines : Bool
  status_style : @style.Style
}

///|
pub fn VimEditor::new(
  text~ : String = "",
  indent_width~ : Int32 = 2,
  show_line_numbers~ : Bool = true,
  style~ : @style.Style = @style.default,
  cursor_style~ : @style.Style = @style.Style::new(reverse=true),
  selection_style~ : @style.Style = @style.Style::new(reverse=true),
  status_style~ : @style.Style = @style.Style::new(reverse=true, bold=true),
) -> VimEditor {
  {
    area: TextArea::new(
      text~,
      indent_width~,
      show_line_numbers~,
      style~,
      cursor_style~,
      selection_style~,
    ),
    state: Normal,
    count: 0,
    pending: "",
    yank: "",
    yank_lines: false,
    status_style,
  }
}

///|
pub fn VimEditor::state(self : VimEditor) -> VimState {
  self.state
}

///|
pub fn VimEditor::mode_label(self : VimEditor) -> String {
  self.state.label()
}

///|
pub fn VimEditor::text(self : VimEditor) -> String {
  self.area.text()
}

///|
pub fn VimEditor::cursor(self : VimEditor) -> (Int32, Int32) {
  self.area.cursor()
}

///|
pub fn VimEditor::area(self : VimEditor) -> TextArea {
  self.area
}

///|
fn VimEditor::take_count(self : VimEditor) -> Int32 {
  let n = if self.count > 0 { self.count } else { 1 }
  self.count = 0
  n
}

///|
fn VimEditor::snapshot(self : VimEditor) -> Unit {
  self.area.run = false
  self.area.checkpoint()
}

///|
/// Feed a key event directly to this Vim editor (handy for headless tests).
pub fn VimEditor::feed(self : VimEditor, key : @event.Key) -> Bool {
  let ctx = Ctx::new(0, @geom.Size::new(80, 24), focused=true)
  self.handle(ctx, Key(key))
}

///|
pub impl Widget for VimEditor with fn render_line(self, row, size) {
  if size.height <= 1 {
    return self.area.render_line(row, size)
  }
  let body_h = size.height - 1
  if row < body_h {
    return self.area.render_line(row, @geom.Size::new(size.width, body_h))
  }
  let badge = " " + self.state.label() + " "
  @strip.Strip::of(badge, self.status_style).pad_to(
    size.width,
    self.status_style,
  )
}

///|
pub impl Widget for VimEditor with fn hint(self, size) {
  let inner = self.area.hint(size)
  @geom.Size::new(inner.width, inner.height + 1)
}

///|
pub impl Widget for VimEditor with fn handle(self, ctx, msg) {
  match msg {
    Focus(gained) => self.area.handle(ctx, Focus(gained))
    Key(key) =>
      match self.state {
        Normal => self.handle_normal(ctx, key)
        Visual | VisualLine => self.handle_visual(ctx, key)
        Insert =>
          match key.code {
            Escape => {
              self.state = Normal
              self.area.run = false
              if self.area.col > 0 {
                self.area.cursor_left(false)
              }
              ctx.repaint()
              true
            }
            _ => self.area.handle(ctx, Key(key))
          }
      }
    other => self.area.handle(ctx, other)
  }
}

///|
pub impl Widget for VimEditor with fn focusable(_self) {
  true
}

///|
pub impl Widget for VimEditor with fn caret(self, size) {
  let body_h = if size.height > 1 { size.height - 1 } else { size.height }
  Widget::caret(self.area, @geom.Size::new(size.width, body_h))
}

///|
pub extend VimEditor with Widget::{caret, focusable, handle, hint, render_line}
