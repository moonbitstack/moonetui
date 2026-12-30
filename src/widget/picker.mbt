// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
pub impl Widget for FileDialog with fn focusable(_self) {
  true
}

///|
fn FileDialog::key(self : FileDialog, ctx : Ctx, key : @event.Key) -> Bool {
  if !key.mods.is_none() {
    return false
  }
  match key.code {
    Up => self.step(-1, ctx)
    Down => self.step(1, ctx)
    PageUp => self.step(-at_least_one(self.page_step()), ctx)
    PageDown => self.step(self.page_step(), ctx)
    Home => self.move_to(0, ctx)
    End => self.move_to(self.shown().length() - 1, ctx)
    Left | Right => {
      ctx.repaint()
      true
    }
    Enter => {
      match self.shown().iter().nth(self.highlighted) {
        Some(index) => self.enter(index, ctx)
        None => self.choose(0, ctx)
      }
      true
    }
    Escape => {
      self.choose(1, ctx)
      true
    }
    Backspace =>
      if self.mode == Save && self.name.length() > 0 {
        self.name = self.name[0:self.name.length() - 1].to_owned()
        ctx.emit(Changed(id=ctx.id, value=self.name))
        ctx.repaint()
        true
      } else {
        false
      }
    Char(code) =>
      match code.to_char() {
        Some(letter) => self.type_char(letter.to_string(), ctx)
        None => false
      }
    _ => false
  }
}

///|
/// In Save, a letter goes into the name; in Open, it jumps to the next entry
/// that starts with it.
fn FileDialog::type_char(self : FileDialog, letter : String, ctx : Ctx) -> Bool {
  if self.mode == Save {
    self.name = self.name + letter
    ctx.emit(Changed(id=ctx.id, value=self.name))
    ctx.repaint()
    return true
  }
  let needle = letter.to_lower()
  let shown = self.shown()
  let from = self.highlighted
  let mut at = 0
  while at < shown.length() {
    let probe = (from + at + 1) % shown.length()
    let entry = self.entries[shown[probe]]
    if entry.name.length() > 0 &&
      entry.name.to_lower().exact_view(start=0, end=1) == needle {
      return self.move_to(probe, ctx)
    }
    at = at + 1
  }
  false
}

///|
/// Enter a directory, or take the file: a directory is reported and left to
/// the caller, which is what walks the tree.
fn FileDialog::enter(self : FileDialog, index : Int32, ctx : Ctx) -> Unit {
  if self.entries[index].dir {
    ctx.emit(Selected(id=ctx.id, index~))
    ctx.repaint()
    return
  }
  self.name = self.entries[index].name
  self.choose(0, ctx)
}

///|
fn FileDialog::step(self : FileDialog, by : Int32, ctx : Ctx) -> Bool {
  let count = self.shown().length()
  if count == 0 {
    return false
  }
  let from = if self.highlighted < 0 { 0 } else { self.highlighted }
  let next = constrain(from + by, 0, count - 1)
  if next == self.highlighted {
    return true
  }
  self.highlighted = next
  self.follow = true
  ctx.repaint()
  true
}

///|
/// Move the highlight to a place in the listing, keeping it in view.
fn FileDialog::move_to(self : FileDialog, place : Int32, ctx : Ctx) -> Bool {
  let count = self.shown().length()
  if count == 0 {
    return false
  }
  let next = constrain(place, 0, count - 1)
  if next == self.highlighted {
    return true
  }
  self.highlighted = next
  self.follow = true
  ctx.repaint()
  true
}

///|
fn FileDialog::choose(self : FileDialog, index : Int32, ctx : Ctx) -> Unit {
  if index < 0 || index >= 2 {
    return
  }
  self.answered = index
  ctx.emit(Selected(id=ctx.id, index~))
  ctx.emit(Dismissed(id=ctx.id))
  ctx.repaint()
}

///|
fn FileDialog::page_step(self : FileDialog) -> Int32 {
  if self.seen > 1 {
    self.seen - 1
  } else {
    1
  }
}

///|
/// The entries the filter lets through, as places in the listing.
fn FileDialog::shown(self : FileDialog) -> Array[Int32] {
  let out : Array[Int32] = []
  for i in 0..<self.entries.length() {
    if self.entries[i].dir || ends_with(self.entries[i].name, self.filter) {
      out.push(i)
    }
  }
  out
}

///|
fn FileDialog::shown_index(self : FileDialog) -> Int32 {
  match self.shown().iter().nth(self.highlighted) {
    Some(index) => index
    None => -1
  }
}

///|
fn FileDialog::first_shown(self : FileDialog) -> Unit {
  let shown = self.shown()
  self.highlighted = if shown.length() > 0 { 0 } else { -1 }
  self.offset = 0
  self.follow = true
}

///|
fn FileDialog::max_offset(self : FileDialog) -> Int32 {
  let slack = self.shown().length() - at_least_zero(self.seen)
  if slack < 0 {
    0
  } else {
    slack
  }
}

///|
fn FileDialog::retitle(self : FileDialog) -> Unit {
  if self.title.length() == 0 {
    self.title = self.mode.confirm() + " file"
  }
}

///|
fn FileDialog::entry_row(
  self : FileDialog,
  entry : FileEntry,
  index : Int32,
  width : Int32,
) -> @strip.Strip {
  let on = index == self.shown_index()
  let ground = if on {
    if self.focused {
      self.highlight
    } else {
      self.blurred_highlight
    }
  } else {
    self.style
  }
  let size_text = if entry.dir { "" } else { size_of(entry.size) }
  let room = at_least_zero(width - 2 - 9)
  let label = if entry.dir {
    clip_to(entry.name + "/", room)
  } else {
    clip_to(entry.name, room)
  }
  let name_style = if on {
    ground
  } else if entry.dir {
    self.dir_style
  } else {
    self.style
  }
  let text_style = if on { ground } else { self.size_style }
  let cells = @strip.str_cells(size_text)
  @strip.Strip::join([
    @strip.Strip::of(" ", ground),
    @strip.Strip::of(label, name_style).pad_to(room, ground),
    @strip.Strip::blank(1, ground),
    @strip.Strip::blank(at_least_zero(8 - cells), ground),
    @strip.Strip::of(size_text, text_style),
    @strip.Strip::blank(1, ground),
  ])
}

///|
/// The name row: what will be written, with a caret when it is being typed.
fn FileDialog::name_row(self : FileDialog, width : Int32) -> @strip.Strip {
  let shown = if self.name.length() > 0 {
    self.name
  } else if self.filter.length() > 0 {
    "*." + self.filter
  } else {
    ""
  }
  let room = at_least_zero(width - 3)
  let body = clip_to(shown, room)
  let caret_style = if self.focused { self.field_style } else { self.style }
  @strip.Strip::join([
    @strip.Strip::of("> ", self.style),
    @strip.Strip::of(body, self.style),
    @strip.Strip::of(" ", caret_style),
  ]).pad_to(width, self.style)
}

///|
fn ends_with(text : String, suffix : String) -> Bool {
  if suffix.length() == 0 {
    return true
  }
  if text.length() < suffix.length() {
    return false
  }
  text.exact_view(start=text.length() - suffix.length()).to_lower() ==
  suffix.to_lower()
}

///|
/// Bytes as a short measure: `812`, `4K`, `3M`.
fn size_of(bytes : Int32) -> String {
  if bytes < 1024 {
    return bytes.to_string() + "B"
  }
  if bytes < 1024 * 1024 {
    return (bytes / 1024).to_string() + "K"
  }
  (bytes / (1024 * 1024)).to_string() + "M"
}

///|
pub extend FileEntry with Debug::{to_repr}

///|
pub extend FileEntry with Eq::{not_equal, equal}

///|
pub extend FileMode with Debug::{to_repr}

///|
pub extend FileMode with Eq::{not_equal, equal}

///|
pub extend FileDialog with Widget::{focusable, handle, hint, render_line}
