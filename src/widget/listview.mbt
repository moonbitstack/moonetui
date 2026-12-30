// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// A list of words drawn from a state the caller keeps: the choice and the
/// scroll are the caller's, so two lists can share them or a caller can set
/// them between frames.
///
/// The arrows move the choice and pull the view to it, a click chooses the row
/// under the pointer, and the wheel scrolls the view on its own.
pub struct StatefulList {
  mut items : Array[String]
  state : ListState
  mut focused : Bool
  style : @style.Style
  highlight : @style.Style
  blurred_highlight : @style.Style
}

///|
pub fn StatefulList::new(
  items~ : Array[String] = [],
  state~ : ListState = ListState::new(),
  style~ : @style.Style = @style.default,
  highlight~ : @style.Style = @style.Style::new(reverse=true),
  blurred_highlight~ : @style.Style = @style.Style::new(dim=true, reverse=true),
) -> StatefulList {
  { items, state, focused: false, style, highlight, blurred_highlight, }
}

///|
pub fn StatefulList::items(self : StatefulList) -> Array[String] {
  self.items
}

///|
pub fn StatefulList::set_items(
  self : StatefulList,
  items : Array[String],
) -> Unit {
  self.items = items
}

///|
/// The state this list draws from and moves.
pub fn StatefulList::state(self : StatefulList) -> ListState {
  self.state
}

///|
pub impl Widget for StatefulList with fn render_line(self, row, size) {
  if size.width <= 0 || size.height <= 0 {
    return @strip.Strip::empty()
  }
  self.state.follow(size.height, self.items.length())
  let at = self.state.offset + row
  if at < 0 || at >= self.items.length() {
    return @strip.Strip::blank(size.width, self.style)
  }
  let on = at == self.state.selected
  let ground = if on {
    if self.focused {
      self.highlight
    } else {
      self.blurred_highlight
    }
  } else {
    self.style
  }
  @strip.Strip::of(clip_to(self.items[at], size.width), ground).pad_to(
    size.width,
    ground,
  )
}

///|
pub impl Widget for StatefulList with fn hint(_self, size) {
  @geom.Size::new(size.width, size.height)
}

///|
pub impl Widget for StatefulList with fn handle(self, ctx, msg) {
  match msg {
    Focus(gained) => {
      self.focused = gained
      ctx.repaint()
      true
    }
    Key(key) => self.key(ctx, key, ctx.size.height)
    Mouse(mouse) =>
      match mouse.kind {
        Down => {
          ctx.emit(TakeFocus(id=ctx.id))
          let at = self.state.offset + mouse.y
          if self.state.select(at, self.items.length()) {
            self.state.follow(ctx.size.height, self.items.length())
            ctx.emit(Selected(id=ctx.id, index=self.state.selected))
            ctx.repaint()
          }
          true
        }
        ScrollUp =>
          if self.state.scroll_by(-1, self.items.length()) {
            ctx.repaint()
            true
          } else {
            false
          }
        ScrollDown =>
          if self.state.scroll_by(1, self.items.length()) {
            ctx.repaint()
            true
          } else {
            false
          }
        _ => false
      }
    _ => false
  }
}

///|
pub impl Widget for StatefulList with fn focusable(_self) {
  true
}

///|
fn StatefulList::key(
  self : StatefulList,
  ctx : Ctx,
  key : @event.Key,
  rows : Int32,
) -> Bool {
  if !key.mods.is_none() {
    return false
  }
  let by = match key.code {
    Up => -1
    Down => 1
    PageUp => -at_least_one(rows - 1)
    PageDown => at_least_one(rows - 1)
    _ =>
      match key.code {
        Home => {
          if self.state.select(0, self.items.length()) {
            self.state.follow(rows, self.items.length())
            ctx.emit(Selected(id=ctx.id, index=self.state.selected))
            ctx.repaint()
          }
          return true
        }
        End => {
          if self.state.select(self.items.length() - 1, self.items.length()) {
            self.state.follow(rows, self.items.length())
            ctx.emit(Selected(id=ctx.id, index=self.state.selected))
            ctx.repaint()
          }
          return true
        }
        _ => return false
      }
  }
  if self.state.move_by(by, self.items.length()) {
    self.state.follow(rows, self.items.length())
    ctx.emit(Selected(id=ctx.id, index=self.state.selected))
    ctx.repaint()
  }
  true
}

///|
/// A table of cells drawn from a state the caller keeps, in the same way.
pub struct StatefulTable {
  mut header : Array[String]
  mut rows : Array[Array[String]]
  state : TableState
  widths : Array[Int32]?
  mut focused : Bool
  style : @style.Style
  header_style : @style.Style
  highlight : @style.Style
  blurred_highlight : @style.Style
  column_highlight : @style.Style
}

///|
pub fn StatefulTable::new(
  rows~ : Array[Array[String]] = [],
  header~ : Array[String] = [],
  state~ : TableState = TableState::new(),
  widths? : Array[Int32],
  style~ : @style.Style = @style.default,
  header_style~ : @style.Style = @style.Style::new(bold=true),
  highlight~ : @style.Style = @style.Style::new(reverse=true),
  blurred_highlight~ : @style.Style = @style.Style::new(dim=true, reverse=true),
  column_highlight~ : @style.Style = @style.Style::new(underline=true),
) -> StatefulTable {
  {
    header,
    rows,
    state,
    widths,
    focused: false,
    style,
    header_style,
    highlight,
    blurred_highlight,
    column_highlight,
  }
}

///|
pub fn StatefulTable::rows(self : StatefulTable) -> Array[Array[String]] {
  self.rows
}

///|
pub fn StatefulTable::set_rows(
  self : StatefulTable,
  rows : Array[Array[String]],
) -> Unit {
  self.rows = rows
}

///|
pub fn StatefulTable::set_header(
  self : StatefulTable,
  header : Array[String],
) -> Unit {
  self.header = header
}

///|
pub fn StatefulTable::state(self : StatefulTable) -> TableState {
  self.state
}
