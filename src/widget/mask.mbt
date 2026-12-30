// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
pub impl Widget for MaskedInput with fn hint(self, size) {
  let cells = @strip.str_cells(self.mask)
  @geom.Size::new(if cells < size.width { cells } else { size.width }, 1)
}

///|
pub impl Widget for MaskedInput with fn handle(self, ctx, msg) {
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
          let place = self.place_at(mouse.x)
          if place >= 0 && place != self.at {
            self.at = place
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
pub impl Widget for MaskedInput with fn focusable(_self) {
  true
}

///|
fn MaskedInput::key(self : MaskedInput, ctx : Ctx, key : @event.Key) -> Bool {
  if !key.mods.is_none() {
    return false
  }
  let slots = slots_of(self.mask)
  match key.code {
    Left => self.step(-1, ctx)
    Right => self.step(1, ctx)
    Home => self.go_to(0, ctx)
    End => self.go_to(self.filled.length() - 1, ctx)
    Backspace => {
      if self.at < 0 {
        return false
      }
      if self.filled[self.at].length() > 0 {
        self.filled[self.at] = ""
      } else if self.at > 0 {
        self.at = self.at - 1
        self.filled[self.at] = ""
      }
      ctx.emit(Changed(id=ctx.id, value=self.text()))
      ctx.repaint()
      true
    }
    Delete => {
      if self.at < 0 {
        return false
      }
      self.filled[self.at] = ""
      ctx.emit(Changed(id=ctx.id, value=self.text()))
      ctx.repaint()
      true
    }
    Enter => {
      ctx.emit(Changed(id=ctx.id, value=self.text()))
      ctx.emit(Submitted(id=ctx.id, value=self.text()))
      true
    }
    Char(code) =>
      match code.to_char() {
        Some(letter) => {
          let text = letter.to_string()
          if self.at < 0 || self.at >= slots.length() {
            return false
          }
          if !slots[self.at].takes(text) {
            // A character the place will not take: try the next one that will,
            // which is how a mask pasted into is filled.
            let mut probe = self.at + 1
            while probe < slots.length() && !slots[probe].takes(text) {
              probe = probe + 1
            }
            if probe >= slots.length() {
              return false
            }
            self.at = probe
          }
          self.filled[self.at] = text
          if self.at + 1 < self.filled.length() {
            self.at = self.at + 1
          }
          ctx.emit(Changed(id=ctx.id, value=self.text()))
          ctx.repaint()
          true
        }
        None => false
      }
    _ => false
  }
}

///|
fn MaskedInput::step(self : MaskedInput, by : Int32, ctx : Ctx) -> Bool {
  self.go_to(self.at + by, ctx)
}

///|
fn MaskedInput::go_to(self : MaskedInput, place : Int32, ctx : Ctx) -> Bool {
  if self.filled.length() == 0 {
    return false
  }
  let next = constrain(place, 0, self.filled.length() - 1)
  if next == self.at {
    return true
  }
  self.at = next
  ctx.repaint()
  true
}

///|
/// The place at `x`, counting in the cells the mask is drawn in.
fn MaskedInput::place_at(self : MaskedInput, x : Int32) -> Int32 {
  let mut at = 0
  let mut used = 0
  for i in 0..<self.mask.length() {
    let glyph = self.mask[i:i + 1].to_owned()
    let span = @strip.str_cells(glyph)
    match Slot::of(glyph) {
      Some(_) => {
        if x < at + span {
          return used
        }
        used = used + 1
      }
      None => ()
    }
    at = at + span
  }
  -1
}

///|
/// The places a mask opens, in the order they come.
fn slots_of(mask : String) -> Array[Slot] {
  let out : Array[Slot] = []
  for i in 0..<mask.length() {
    match Slot::of(mask[i:i + 1].to_owned()) {
      Some(slot) => out.push(slot)
      None => ()
    }
  }
  out
}

///|
pub extend Slot with Debug::{to_repr}

///|
pub extend Slot with Eq::{not_equal, equal}

///|
pub extend MaskedInput with Widget::{focusable, handle, hint, render_line}

///|
/// The column the slot under the cursor is drawn at: the cells of every
/// literal and slot before it.
fn MaskedInput::column(self : MaskedInput) -> Int32 {
  let mut used = 0
  let mut column = 0
  for i in 0..<self.mask.length() {
    let glyph = self.mask[i:i + 1].to_owned()
    match Slot::of(glyph) {
      Some(_) => {
        if used == self.at {
          return column
        }
        let shown = if used < self.filled.length() &&
          self.filled[used].length() > 0 {
          self.filled[used]
        } else {
          self.placeholder
        }
        column = column + @strip.str_cells(shown)
        used = used + 1
      }
      None => column = column + @strip.str_cells(glyph)
    }
  }
  column
}

///|
pub impl Widget for MaskedInput with fn caret(self, size) {
  guard self.focused && self.at >= 0 && self.caret is Some(caret) else {
    return None
  }
  let x = self.column()
  if x >= size.width {
    return None
  }
  Some(({ x, y: 0, }, caret))
}
