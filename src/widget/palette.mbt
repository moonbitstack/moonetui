// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
pub impl Widget for CommandPalette with fn focusable(_self) {
  true
}

///|
fn CommandPalette::key(
  self : CommandPalette,
  ctx : Ctx,
  key : @event.Key,
) -> Bool {
  if !key.mods.is_none() {
    return false
  }
  match key.code {
    Up => self.step(-1, ctx)
    Down => self.step(1, ctx)
    Home => self.move_to(0, ctx)
    End => self.move_to(self.matches().length() - 1, ctx)
    PageUp => self.step(-at_least_one(self.page_step()), ctx)
    PageDown => self.step(self.page_step(), ctx)
    Escape => {
      ctx.emit(Dismissed(id=ctx.id))
      true
    }
    Enter =>
      match self.matches().iter().nth(self.highlighted) {
        Some(index) => {
          self.choose(index, ctx)
          true
        }
        None => false
      }
    Backspace =>
      if self.query.length() == 0 {
        false
      } else {
        self.query = self.query[0:self.query.length() - 1].to_owned()
        self.first_match()
        ctx.emit(Changed(id=ctx.id, value=self.query))
        ctx.repaint()
        true
      }
    Char(code) =>
      match code.to_char() {
        Some(letter) => {
          self.query = self.query + letter.to_string()
          self.first_match()
          ctx.emit(Changed(id=ctx.id, value=self.query))
          ctx.repaint()
          true
        }
        None => false
      }
    _ => false
  }
}

///|
fn CommandPalette::command_row(
  self : CommandPalette,
  command : Command,
  index : Int32,
  width : Int32,
) -> @strip.Strip {
  let on = index == self.current()
  let ground = if on {
    if self.focused {
      self.highlight
    } else {
      self.blurred_highlight
    }
  } else {
    self.style
  }
  let tail = if command.key.length() > 0 { " " + command.key } else { "" }
  let room = at_least_zero(width - 3 - @strip.str_cells(tail))
  let label = if command.hint.length() > 0 {
    command.name + "  " + command.hint
  } else {
    command.name
  }
  @strip.Strip::join([
    @strip.Strip::of(" ", ground),
    @strip.Strip::of(clip_to(label, room), ground).pad_to(room, ground),
    @strip.Strip::of(" ", ground),
    @strip.Strip::of(tail, if on { ground } else { self.key_style }),
    @strip.Strip::of(" ", ground),
  ])
}

///|
/// The command highlighted, as a place in the list of commands.
fn CommandPalette::current(self : CommandPalette) -> Int32 {
  match self.matches().iter().nth(self.highlighted) {
    Some(index) => index
    None => -1
  }
}

///|
fn CommandPalette::first_match(self : CommandPalette) -> Unit {
  let found = self.matches()
  self.highlighted = if found.length() > 0 { 0 } else { -1 }
  self.offset = 0
}

///|
fn CommandPalette::step(self : CommandPalette, by : Int32, ctx : Ctx) -> Bool {
  let count = self.matches().length()
  if count == 0 {
    return false
  }
  let from = if self.highlighted < 0 { 0 } else { self.highlighted }
  let next = constrain(from + by, 0, count - 1)
  if next == self.highlighted {
    return true
  }
  self.highlighted = next
  ctx.repaint()
  true
}

///|
fn CommandPalette::move_to(
  self : CommandPalette,
  place : Int32,
  ctx : Ctx,
) -> Bool {
  let count = self.matches().length()
  if count == 0 {
    return false
  }
  let next = constrain(place, 0, count - 1)
  if next == self.highlighted {
    return true
  }
  self.highlighted = next
  ctx.repaint()
  true
}

///|
fn CommandPalette::choose(
  self : CommandPalette,
  index : Int32,
  ctx : Ctx,
) -> Unit {
  self.run = index
  ctx.emit(Selected(id=ctx.id, index~))
  ctx.repaint()
}

///|
fn CommandPalette::page_step(self : CommandPalette) -> Int32 {
  if self.seen > 1 {
    self.seen - 1
  } else {
    1
  }
}

///|
fn CommandPalette::max_offset(self : CommandPalette) -> Int32 {
  let slack = self.matches().length() - at_least_zero(self.seen)
  if slack < 0 {
    0
  } else {
    slack
  }
}

///|
/// How well `query` reads out of `name`: the fewer characters skipped over and
/// the earlier it starts, the lower the score. No score at all means the
/// query's characters are not there in order.
fn score_of(name : String, query : String) -> Int32? {
  let text = name.to_lower()
  let needle = query.to_lower()
  if needle.length() == 0 {
    return Some(0)
  }
  if needle.length() > text.length() {
    return None
  }
  let mut at = 0
  let mut score = 0
  let mut last = -1
  for i in 0..<needle.length() {
    let wanted = needle[i]
    let mut found = -1
    while at < text.length() {
      if text[at] == wanted {
        found = at
        break
      }
      at = at + 1
    }
    if found < 0 {
      return None
    }
    if last >= 0 {
      score = score + found - last - 1
    } else {
      score = score + found
    }
    last = found
    at = found + 1
  }
  Some(score)
}

///|
pub extend Command with Debug::{to_repr}

///|
pub extend Command with Eq::{not_equal, equal}

///|
pub extend CommandPalette with Widget::{focusable, handle, hint, render_line}
