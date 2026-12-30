// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
pub impl Widget for MenuBar with fn handle(self, ctx, msg) {
  match msg {
    Focus(gained) => {
      self.focused = gained
      if !gained {
        self.open = -1
      }
      ctx.repaint()
      true
    }
    Key(key) => self.key(ctx, key)
    Mouse(mouse) =>
      match mouse.kind {
        Down => {
          ctx.emit(TakeFocus(id=ctx.id))
          if mouse.y == 0 {
            match self.title_at(mouse.x) {
              Some(index) =>
                if self.open == index {
                  self.open = -1
                  ctx.repaint()
                } else {
                  self.open = index
                  self.at = index
                  ctx.repaint()
                }
              None => ()
            }
          } else if self.open >= 0 && self.open < self.menus.length() {
            let menu = self.menus[self.open]
            let left = self.drop_left(ctx.size.width, menu)
            let width = self.drop_width(ctx.size.width, menu)
            let inside = { ..mouse, x: mouse.x - left, y: mouse.y - 1, }
            if inside.x >= 0 && inside.x < width {
              let inner = Ctx::new(
                ctx.id,
                @geom.Size::new(width, ctx.size.height - 1),
                focused=true,
              )
              menu.handle(inner, Mouse(inside)) |> ignore
              for out in inner.asked() {
                match out {
                  Selected(index~, ..) => self.choose(self.open, index, ctx)
                  TakeFocus(..) | Repaint(..) => ()
                  _ => ctx.emit(out)
                }
              }
            }
          }
          true
        }
        Move =>
          if mouse.y == 0 {
            match self.title_at(mouse.x) {
              Some(index) =>
                if index != self.at {
                  self.at = index
                  ctx.repaint()
                }
              None => ()
            }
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
pub impl Widget for MenuBar with fn focusable(_self) {
  true
}

///|
fn MenuBar::key(self : MenuBar, ctx : Ctx, key : @event.Key) -> Bool {
  if !key.mods.is_none() || self.titles.length() == 0 {
    return false
  }
  if self.open >= 0 {
    let menu = self.menus[self.open]
    match key.code {
      Left => self.along(-1, ctx)
      Right => self.along(1, ctx)
      Escape => {
        self.open = -1
        ctx.repaint()
        true
      }
      Up => self.in_menu(menu, -1, ctx)
      Down => self.in_menu(menu, 1, ctx)
      Home => self.in_menu_to(menu, 0, ctx)
      End => self.in_menu_to(menu, menu.items.length() - 1, ctx)
      Enter | Char(32) =>
        match menu.highlighted {
          -1 => false
          at => {
            self.choose(self.open, at, ctx)
            true
          }
        }
      _ => false
    }
  } else {
    match key.code {
      Left => self.along(-1, ctx)
      Right => self.along(1, ctx)
      Down | Enter => {
        self.open = self.at
        ctx.repaint()
        true
      }
      Escape => false
      Char(code) =>
        match code.to_char() {
          Some(letter) => self.by_letter(letter.to_string(), ctx)
          None => false
        }
      _ => false
    }
  }
}

///|
/// Move along the bar, taking the open list with it.
fn MenuBar::along(self : MenuBar, by : Int32, ctx : Ctx) -> Bool {
  let count = self.titles.length()
  let next = (self.at + by + count) % count
  self.at = next
  if self.open >= 0 {
    self.open = next
  }
  ctx.repaint()
  true
}

///|
fn MenuBar::by_letter(self : MenuBar, letter : String, ctx : Ctx) -> Bool {
  let needle = letter.to_lower()
  for i in 0..<self.titles.length() {
    if self.titles[i].length() > 0 &&
      self.titles[i].to_lower().exact_view(start=0, end=1) == needle {
      self.at = i
      ctx.repaint()
      return true
    }
  }
  false
}

///|
fn MenuBar::in_menu(
  _self : MenuBar,
  menu : Menu,
  by : Int32,
  ctx : Ctx,
) -> Bool {
  let inner = Ctx::new(
    ctx.id,
    @geom.Size::new(menu.width_of(), 4),
    focused=true,
  )
  let took = menu.step(by, inner)
  if took {
    ctx.repaint()
  }
  took
}

///|
fn MenuBar::in_menu_to(
  _self : MenuBar,
  menu : Menu,
  place : Int32,
  ctx : Ctx,
) -> Bool {
  let inner = Ctx::new(
    ctx.id,
    @geom.Size::new(menu.width_of(), 4),
    focused=true,
  )
  let took = menu.move_to(place, inner)
  if took {
    ctx.repaint()
  }
  took
}

///|
/// Take an item of an open list: the message carries the list and the item,
/// and the bar closes.
fn MenuBar::choose(
  self : MenuBar,
  menu : Int32,
  index : Int32,
  ctx : Ctx,
) -> Unit {
  self.picked = Some((menu, index))
  self.open = -1
  ctx.emit(MenuPicked(id=ctx.id, menu~, index~))
  ctx.repaint()
}

///|
fn MenuBar::title_at(self : MenuBar, x : Int32) -> Int32? {
  let mut at = 0
  for i in 0..<self.titles.length() {
    let span = @strip.str_cells(self.titles[i]) + 2
    if x < at + span {
      return Some(i)
    }
    at = at + span
  }
  None
}

///|
/// Where a title's list starts, which is where the title does.
fn MenuBar::title_left(self : MenuBar, index : Int32) -> Int32 {
  let mut at = 0
  for i in 0..<index {
    at = at + @strip.str_cells(self.titles[i]) + 2
  }
  at
}

///|
fn MenuBar::drop_width(_self : MenuBar, room : Int32, menu : Menu) -> Int32 {
  let wanted = menu.width_of()
  if wanted < room {
    wanted
  } else {
    room
  }
}

///|
/// A list drops under its own title, but never off the right edge.
fn MenuBar::drop_left(self : MenuBar, room : Int32, menu : Menu) -> Int32 {
  let wanted = self.title_left(self.open)
  let width = self.drop_width(room, menu)
  let most = at_least_zero(room - width)
  if wanted < most {
    wanted
  } else {
    most
  }
}

///|
pub extend Item with Debug::{to_repr}

///|
pub extend Item with Eq::{not_equal, equal}

///|
pub extend Menu with Widget::{focusable, handle, hint, render_line}

///|
pub extend MenuBar with Widget::{focusable, handle, hint, render_line}
