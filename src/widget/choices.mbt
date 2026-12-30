// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
pub impl Widget for SelectionList with fn handle(self, ctx, msg) {
  match msg {
    Focus(gained) => {
      self.focused = gained
      ctx.repaint()
      true
    }
    Key(key) => {
      if !key.mods.is_none() {
        return false
      }
      match key.code {
        Up => {
          self.move_highlight(
            find_selection(self.options, self.highlighted, -1),
            ctx,
          )
          true
        }
        Down => {
          self.move_highlight(
            find_selection(self.options, self.highlighted, 1),
            ctx,
          )
          true
        }
        Home => {
          self.move_highlight(find_selection(self.options, -1, 1), ctx)
          true
        }
        End => {
          self.move_highlight(
            find_selection(self.options, self.options.length(), -1),
            ctx,
          )
          true
        }
        PageUp => {
          self.move_highlight(self.page(-1), ctx)
          true
        }
        PageDown => {
          self.move_highlight(self.page(1), ctx)
          true
        }
        Enter | Char(32) => {
          self.toggle_highlighted(ctx)
          true
        }
        _ => false
      }
    }
    Mouse(mouse) =>
      match mouse.kind {
        Down => {
          ctx.emit(TakeFocus(id=ctx.id))
          let index = self.offset + mouse.y
          if index >= 0 && index < self.options.length() {
            self.hover = index
            if !self.options[index].disabled {
              self.move_highlight(index, ctx)
              self.toggle_at(index, ctx)
            }
          }
          true
        }
        Move => {
          let index = self.offset + mouse.y
          if index >= 0 && index < self.options.length() && index != self.hover {
            self.hover = index
            ctx.repaint()
          }
          true
        }
        ScrollUp => {
          self.offset = self.offset - 1
          self.follow = false
          ctx.repaint()
          true
        }
        ScrollDown => {
          self.offset = self.offset + 1
          self.follow = false
          ctx.repaint()
          true
        }
        _ => false
      }
    _ => false
  }
}

///|
pub impl Widget for SelectionList with fn focusable(_self) {
  true
}

///|
fn SelectionList::first(self : SelectionList) -> Unit {
  self.highlighted = find_selection(self.options, -1, 1)
  self.follow = true
}

///|
fn SelectionList::move_highlight(
  self : SelectionList,
  index : Int32,
  ctx : Ctx,
) -> Unit {
  if index < 0 || index >= self.options.length() || index == self.highlighted {
    return
  }
  self.highlighted = index
  self.follow = true
  ctx.emit(Highlighted(id=ctx.id, index~))
  ctx.repaint()
}

///|
fn SelectionList::toggle_highlighted(self : SelectionList, ctx : Ctx) -> Unit {
  let at = self.highlighted()
  if at < 0 || self.options[at].disabled {
    return
  }
  self.toggle_at(at, ctx)
}

///|
fn SelectionList::toggle_at(
  self : SelectionList,
  index : Int32,
  ctx : Ctx,
) -> Unit {
  self.states[index] = !self.states[index]
  ctx.emit(ToggledAt(id=ctx.id, index~, on=self.states[index]))
  ctx.emit(Changed(id=ctx.id, value=self.selected().join(",")))
  ctx.repaint()
}

///|
fn SelectionList::scroll_to_fit(self : SelectionList, height : Int32) -> Unit {
  self.seen = height
  let count = self.options.length()
  let max = count - height
  self.offset = clamp(self.offset, 0, if max < 0 { 0 } else { max })
  if !self.follow || self.highlighted < 0 {
    return
  }
  self.follow = false
  if self.highlighted < self.offset {
    self.offset = self.highlighted
  } else if height > 0 && self.highlighted >= self.offset + height {
    self.offset = self.highlighted - height + 1
  }
  self.offset = clamp(self.offset, 0, if max < 0 { 0 } else { max })
}

///|
fn find_selection(
  options : Array[Selection],
  anchor : Int32,
  direction : Int32,
) -> Int32 {
  let count = options.length()
  if count == 0 {
    return -1
  }
  let mut probe = anchor + direction
  let mut steps = 0
  while steps < count {
    if probe < 0 {
      probe = count - 1
    } else if probe >= count {
      probe = 0
    }
    if !options[probe].disabled {
      return probe
    }
    probe = probe + direction
    steps = steps + 1
  }
  -1
}

///|
pub extend Selection with Debug::{to_repr}

///|
pub extend Selection with Eq::{not_equal, equal}

///|
pub extend SelectionList with Debug::{to_repr}

///|
pub extend SelectionList with Eq::{not_equal, equal}

///|
pub extend SelectionList with Widget::{focusable, handle, hint, render_line}

///|
/// The enabled option a page away in `direction`, else the nearest one short of
/// it. A page never wraps round the list.
fn SelectionList::page(self : SelectionList, direction : Int32) -> Int32 {
  let count = self.options.length()
  guard count > 0 else { return -1 }
  let step = if self.seen > 1 { self.seen - 1 } else { 1 }
  let target = clamp(self.highlighted + direction * step, 0, count - 1)
  for probe = target; probe >= 0 && probe < count; probe = probe + direction {
    if !self.options[probe].disabled {
      return probe
    }
  }
  for probe = target - direction
      probe >= 0 && probe < count
      probe = probe - direction {
    if !self.options[probe].disabled {
      return probe
    }
  }
  -1
}
