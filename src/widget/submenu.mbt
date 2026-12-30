// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn Menu::key(self : Menu, ctx : Ctx, key : @event.Key) -> Bool {
  if !key.mods.is_none() {
    return false
  }
  match key.code {
    Up => self.step(-1, ctx)
    Down => self.step(1, ctx)
    Home => self.move_to(0, ctx)
    End => self.move_to(self.items.length() - 1, ctx)
    Enter | Char(32) =>
      match self.highlighted {
        -1 => false
        at => {
          self.take(at, ctx)
          true
        }
      }
    Escape => {
      ctx.emit(Dismissed(id=ctx.id))
      true
    }
    _ => false
  }
}

///|
fn Menu::first_item(self : Menu) -> Unit {
  self.highlighted = -1
  self.step(1, Ctx::new(0, @geom.Size::new(1, 1))) |> ignore
}

///|
fn Menu::step(self : Menu, by : Int32, ctx : Ctx) -> Bool {
  let count = self.items.length()
  if count == 0 {
    return false
  }
  let mut probe = if self.highlighted < 0 {
    if by > 0 {
      -1
    } else {
      count
    }
  } else {
    self.highlighted
  }
  let mut steps = 0
  while steps < count {
    probe = probe + by
    if probe < 0 {
      probe = count - 1
    } else if probe >= count {
      probe = 0
    }
    if self.items[probe].is_enabled() {
      if probe == self.highlighted {
        return true
      }
      self.highlighted = probe
      ctx.repaint()
      return true
    }
    steps = steps + 1
  }
  false
}

///|
fn Menu::move_to(self : Menu, place : Int32, ctx : Ctx) -> Bool {
  let count = self.items.length()
  if count == 0 {
    return false
  }
  let mut probe = constrain(place, 0, count - 1)
  let mut steps = 0
  while steps < count {
    if self.items[probe].is_enabled() {
      if probe == self.highlighted {
        return true
      }
      self.highlighted = probe
      ctx.repaint()
      return true
    }
    probe = probe + 1
    if probe >= count {
      probe = 0
    }
    steps = steps + 1
  }
  false
}

///|
fn Menu::take(self : Menu, index : Int32, ctx : Ctx) -> Unit {
  if index < 0 ||
    index >= self.items.length() ||
    !self.items[index].is_enabled() {
    return
  }
  self.taken = index
  ctx.emit(Selected(id=ctx.id, index~))
  ctx.repaint()
}

///|
/// The titles along the top of a screen, and the list each one drops.
///
/// The bar is one row until a menu is open, when it grows to hold that menu
/// underneath its title, the way a select grows to hold its options. The
/// arrows move along the bar and then down the items, Enter opens and takes,
/// and Escape closes.
pub struct MenuBar {
  titles : Array[String]
  menus : Array[Menu]
  mut at : Int32
  mut open : Int32
  mut picked : (Int32, Int32)?
  mut focused : Bool
  style : @style.Style
  bar_style : @style.Style
  highlight : @style.Style
  open_style : @style.Style
}

///|
pub fn MenuBar::new(
  style~ : @style.Style = @style.default,
  bar_style~ : @style.Style = @style.default,
  highlight~ : @style.Style = @style.Style::new(reverse=true),
  open_style~ : @style.Style = @style.Style::new(reverse=true),
) -> MenuBar {
  {
    titles: [],
    menus: [],
    at: -1,
    open: -1,
    picked: None,
    focused: false,
    style,
    bar_style,
    highlight,
    open_style,
  }
}

///|
pub fn MenuBar::add(
  self : MenuBar,
  title : String,
  items : Array[Item],
) -> Unit {
  self.titles.push(title)
  self.menus.push(Menu::new(items~))
  if self.at < 0 {
    self.at = 0
  }
}

///|
pub fn MenuBar::titles(self : MenuBar) -> Array[String] {
  self.titles
}

///|
/// Whether a list is showing, and which one.
pub fn MenuBar::is_open(self : MenuBar) -> Bool {
  self.open >= 0
}

///|
pub fn MenuBar::opened(self : MenuBar) -> Int32 {
  self.open
}

///|
pub fn MenuBar::close(self : MenuBar) -> Unit {
  self.open = -1
}

///|
/// The menu and the item last taken, as a pair.
pub fn MenuBar::taken(self : MenuBar) -> (Int32, Int32)? {
  self.picked
}

///|
pub impl Widget for MenuBar with fn render_line(self, row, size) {
  if size.width <= 0 || size.height <= 0 {
    return @strip.Strip::empty()
  }
  if row == 0 {
    let segs : Array[@strip.Strip] = []
    for i in 0..<self.titles.length() {
      let ground = if i == self.at {
        if self.open >= 0 {
          self.open_style
        } else if self.focused {
          self.highlight
        } else {
          self.style
        }
      } else {
        self.bar_style
      }
      segs.push(@strip.Strip::of(" " + self.titles[i] + " ", ground))
    }
    return @strip.Strip::join(segs).pad_to(size.width, self.bar_style)
  }
  if self.open < 0 || self.open >= self.menus.length() {
    return @strip.Strip::blank(size.width, self.style)
  }
  let menu = self.menus[self.open]
  let left = self.drop_left(size.width, menu)
  let width = self.drop_width(size.width, menu)
  let height = smallest(menu.items.length() + 2, size.height - 1)
  if row >= height + 1 || width <= 0 {
    return @strip.Strip::blank(size.width, self.style)
  }
  let dropped = menu.render_line(row - 1, @geom.Size::new(width, height))
  @strip.Strip::join([
    @strip.Strip::blank(left, self.style),
    dropped,
    @strip.Strip::blank(at_least_zero(size.width - left - width), self.style),
  ])
}

///|
pub impl Widget for MenuBar with fn hint(self, size) {
  if self.open < 0 || self.open >= self.menus.length() {
    return @geom.Size::new(size.width, 1)
  }
  let menu = self.menus[self.open]
  let rows = smallest(menu.items.length() + 2, size.height - 1)
  @geom.Size::new(size.width, 1 + at_least_zero(rows))
}
