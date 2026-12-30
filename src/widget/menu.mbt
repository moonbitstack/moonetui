// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// One line of a menu: a label, the keys that do the same thing, a tick for
/// a setting that is on, or a rule between two groups of them.
#derive(Eq, Debug)
pub(all) struct Item {
  label : String
  shortcut : String
  checked : Bool
  enabled : Bool
  rule : Bool
}

///|
pub fn Item::new(
  label : String,
  shortcut~ : String = "",
  checked~ : Bool = false,
  enabled~ : Bool = true,
) -> Item {
  { label, shortcut, checked, enabled, rule: false, }
}

///|
pub fn Item::separator() -> Item {
  { label: "", shortcut: "", checked: false, enabled: false, rule: true, }
}

///|
pub fn Item::is_separator(self : Item) -> Bool {
  self.rule
}

///|
pub fn Item::is_enabled(self : Item) -> Bool {
  self.enabled && !self.rule
}

///|
/// A list of items in a frame: what drops from a menu bar, and what stands on
/// its own as a popup.
///
/// The arrows move over the items, skipping rules and what is off, Enter takes
/// the one highlighted and Escape closes without taking one.
pub struct Menu {
  mut items : Array[Item]
  mut highlighted : Int32
  mut taken : Int32
  mut focused : Bool
  style : @style.Style
  dim_style : @style.Style
  shortcut_style : @style.Style
  border_style : @style.Style
  highlight : @style.Style
  blurred_highlight : @style.Style
}

///|
pub fn Menu::new(
  items~ : Array[Item] = [],
  style~ : @style.Style = @style.default,
  dim_style~ : @style.Style = @style.Style::new(dim=true),
  shortcut_style~ : @style.Style = @style.Style::new(dim=true),
  border_style~ : @style.Style = @style.default,
  highlight~ : @style.Style = @style.Style::new(reverse=true),
  blurred_highlight~ : @style.Style = @style.Style::new(dim=true, reverse=true),
) -> Menu {
  let menu : Menu = {
    items,
    highlighted: -1,
    taken: -1,
    focused: false,
    style,
    dim_style,
    shortcut_style,
    border_style,
    highlight,
    blurred_highlight,
  }
  menu.first_item()
  menu
}

///|
pub fn Menu::set_items(self : Menu, items : Array[Item]) -> Unit {
  self.items = items
  self.first_item()
}

///|
pub fn Menu::items(self : Menu) -> Array[Item] {
  self.items
}

///|
pub fn Menu::highlighted(self : Menu) -> Int32 {
  self.highlighted
}

///|
/// The item taken, if one has been.
pub fn Menu::taken(self : Menu) -> Int32? {
  if self.taken >= 0 && self.taken < self.items.length() {
    Some(self.taken)
  } else {
    None
  }
}

///|
/// The columns the widest item needs, frame included.
pub fn Menu::width_of(self : Menu) -> Int32 {
  let mut widest = 0
  for item in self.items {
    let cells = @strip.str_cells(item.label) +
      (if item.checked { 2 } else { 0 }) +
      (if item.shortcut.length() > 0 {
        @strip.str_cells(item.shortcut) + 2
      } else {
        0
      })
    if cells > widest {
      widest = cells
    }
  }
  widest + 6
}

///|
pub impl Widget for Menu with fn render_line(self, row, size) {
  if size.width < 2 || size.height < 2 {
    return @strip.Strip::blank(size.width, self.style)
  }
  if row == 0 || row == size.height - 1 {
    return frame_edge(
      size,
      "",
      self.border_style,
      self.border_style,
      top=row == 0,
    )
  }
  let inner_w = size.width - 2
  let at = row - 1
  if at >= self.items.length() {
    return @strip.Strip::join([
      @strip.Strip::of("│", self.border_style),
      @strip.Strip::blank(inner_w, self.style),
      @strip.Strip::of("│", self.border_style),
    ])
  }
  let item = self.items[at]
  if item.rule {
    return @strip.Strip::of(
      "├" + repeat_glyph("─", inner_w) + "┤",
      self.border_style,
    )
  }
  let body = {
    let on = at == self.highlighted
    let ground = if on {
      if self.focused {
        self.highlight
      } else {
        self.blurred_highlight
      }
    } else {
      self.style
    }
    let lead = if item.checked { "✓ " } else { "  " }
    let text = if item.enabled { ground } else { self.dim_style }
    let room = at_least_zero(inner_w - 2 - @strip.str_cells(item.shortcut))
    @strip.Strip::join([
      @strip.Strip::of(" ", ground),
      @strip.Strip::of(lead, ground),
      @strip.Strip::of(clip_to(item.label, room - 2), text).pad_to(
        at_least_zero(room - 2),
        ground,
      ),
      @strip.Strip::of(item.shortcut, self.shortcut_style),
      @strip.Strip::of(" ", ground),
    ])
  }
  @strip.Strip::join([
    @strip.Strip::of("│", self.border_style),
    body.pad_to(inner_w, self.style),
    @strip.Strip::of("│", self.border_style),
  ])
}

///|
pub impl Widget for Menu with fn hint(self, size) {
  let width = if self.width_of() < size.width {
    self.width_of()
  } else {
    size.width
  }
  @geom.Size::new(width, self.items.length() + 2)
}

///|
pub impl Widget for Menu with fn handle(self, ctx, msg) {
  match msg {
    Focus(gained) => {
      self.focused = gained
      ctx.repaint()
      true
    }
    Key(key) => self.key(ctx, key)
    Mouse(mouse) =>
      match mouse.kind {
        Down => {
          ctx.emit(TakeFocus(id=ctx.id))
          let at = mouse.y - 1
          if at >= 0 && at < self.items.length() && self.items[at].is_enabled() {
            self.take(at, ctx)
          }
          true
        }
        Move => {
          let at = mouse.y - 1
          if at >= 0 &&
            at < self.items.length() &&
            self.items[at].is_enabled() &&
            at != self.highlighted {
            self.highlighted = at
            ctx.repaint()
          }
          true
        }
        _ => false
      }
    _ => false
  }
}

///|
pub impl Widget for Menu with fn focusable(_self) {
  true
}
