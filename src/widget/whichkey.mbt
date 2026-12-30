// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// A single multi-key chord binding shown in the `WhichKey` panel.
#derive(Eq, Debug)
pub(all) struct Chord {
  keys : Array[String]
  label : String
  group : String
}

///|
pub extend Chord with Debug::{to_repr}

///|
pub extend Chord with Eq::{equal, not_equal}

///|
/// Bottom key-hint overlay that pops up after pressing a chord prefix
/// (such as `"Space"` or `"Ctrl-x"`), displaying all matching next keys.
pub struct WhichKey {
  bindings : Array[Chord]
  mut prefix : Array[String]
  mut open : Bool
  title_style : @style.Style
  key_style : @style.Style
  style : @style.Style
}

///|
pub fn WhichKey::new(
  bindings~ : Array[Chord] = [],
  title_style~ : @style.Style = @style.Style::new(fg=@style.cyan, bold=true),
  key_style~ : @style.Style = @style.Style::new(fg=@style.yellow, bold=true),
  style~ : @style.Style = @style.default,
) -> WhichKey {
  { bindings, prefix: [], open: false, title_style, key_style, style, }
}

///|
pub fn WhichKey::register(
  self : WhichKey,
  keys : Array[String],
  label : String,
  group~ : String = "",
) -> Unit {
  self.bindings.push({ keys, label, group, })
}

///|
pub fn WhichKey::is_open(self : WhichKey) -> Bool {
  self.open
}

///|
pub fn WhichKey::prefix(self : WhichKey) -> Array[String] {
  self.prefix
}

///|
pub fn WhichKey::reset(self : WhichKey) -> Unit {
  self.prefix = []
  self.open = false
}

///|
fn WhichKey::matches_prefix(binding : Chord, prefix : Array[String]) -> Bool {
  if binding.keys.length() < prefix.length() {
    return false
  }
  for i in 0..<prefix.length() {
    if binding.keys[i] != prefix[i] {
      return false
    }
  }
  true
}

///|
/// Return the bindings strictly deeper than the active prefix.
pub fn WhichKey::candidates(self : WhichKey) -> Array[Chord] {
  let out : Array[Chord] = []
  for b in self.bindings {
    if b.keys.length() > self.prefix.length() &&
      WhichKey::matches_prefix(b, self.prefix) {
      out.push(b)
    }
  }
  out
}

///|
/// Process a key token in the active chord sequence. Returns `Some(label)` on
/// an exact leaf match, or `None` while opening/updating the prefix panel.
pub fn WhichKey::press(self : WhichKey, key : String) -> String? {
  if key == "Escape" {
    self.reset()
    return None
  }
  let next : Array[String] = []
  for p in self.prefix {
    next.push(p)
  }
  next.push(key)
  let mut has_child = false
  for b in self.bindings {
    if WhichKey::matches_prefix(b, next) {
      if b.keys.length() == next.length() {
        self.reset()
        return Some(b.label)
      }
      has_child = true
    }
  }
  if has_child {
    self.prefix = next
    self.open = true
  } else {
    self.reset()
  }
  None
}

///|
pub impl Widget for WhichKey with fn render_line(self, row, size) {
  if !self.open || size.width <= 0 || size.height <= 0 {
    return @strip.Strip::empty()
  }
  if row == 0 {
    let header = " " + self.prefix.join(" ") + " -> "
    return @strip.Strip::of(header, self.title_style).pad_to(
      size.width,
      self.title_style,
    )
  }
  let items = self.candidates()
  let idx = row - 1
  if idx < 0 || idx >= items.length() {
    return @strip.Strip::blank(size.width, self.style)
  }
  let item = items[idx]
  let next_key = item.keys[self.prefix.length()]
  let desc = if item.group.is_empty() {
    item.label
  } else {
    "[" + item.group + "] " + item.label
  }
  @strip.Strip::join([
    @strip.Strip::of(" " + next_key + " ", self.key_style),
    @strip.Strip::of(" -> " + desc, self.style),
  ]).pad_to(size.width, self.style)
}

///|
pub impl Widget for WhichKey with fn hint(self, _size) {
  if !self.open {
    return @geom.Size::new(0, 0)
  }
  @geom.Size::new(40, self.candidates().length() + 1)
}

///|
pub impl Widget for WhichKey with fn handle(_self, _ctx, _msg) {
  false
}

///|
pub impl Widget for WhichKey with fn focusable(_self) {
  false
}

///|
pub extend WhichKey with Widget::{focusable, handle, hint, render_line}
