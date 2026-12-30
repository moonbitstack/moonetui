// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Dim a `Style` toward black for modal backdrops.
pub fn dim_style(style : @style.Style, factor~ : Int32 = 45) -> @style.Style {
  style.dim_by(factor~)
}

///|
/// Dim every segment of a `Strip` by `factor` (0..=100).
pub fn dim_strip(strip : @strip.Strip, factor~ : Int32 = 45) -> @strip.Strip {
  let out : Array[@strip.Strip] = []
  for seg in strip.segs {
    out.push(@strip.Strip::of(seg.text, dim_style(seg.style, factor~)))
  }
  @strip.Strip::join(out)
}

///|
/// Modal overlay container that dims the underlying backdrop, centres `dialog`,
/// traps `Tab` focus and isolates wheel/key input while open.
pub struct Backdrop {
  mut background : Array[@strip.Strip]
  dialog : &Widget
  dialog_size : @geom.Size
  mut open : Bool
  dim_factor : Int32
  dismiss_on_esc : Bool
  dismiss_on_click : Bool
}

///|
pub fn Backdrop::new(
  dialog : &Widget,
  dialog_size : @geom.Size,
  background~ : Array[@strip.Strip] = [],
  open~ : Bool = true,
  dim_factor~ : Int32 = 45,
  dismiss_on_esc~ : Bool = true,
  dismiss_on_click~ : Bool = true,
) -> Backdrop {
  {
    background,
    dialog,
    dialog_size,
    open,
    dim_factor,
    dismiss_on_esc,
    dismiss_on_click,
  }
}

///|
pub fn Backdrop::is_open(self : Backdrop) -> Bool {
  self.open
}

///|
pub fn Backdrop::set_open(self : Backdrop, open : Bool) -> Unit {
  self.open = open
}

///|
pub fn Backdrop::set_background(
  self : Backdrop,
  rows : Array[@strip.Strip],
) -> Unit {
  self.background = rows
}

///|
fn Backdrop::dialog_rect(self : Backdrop, size : @geom.Size) -> @geom.Region {
  let w = if self.dialog_size.width < size.width {
    self.dialog_size.width
  } else {
    size.width
  }
  let h = if self.dialog_size.height < size.height {
    self.dialog_size.height
  } else {
    size.height
  }
  let x = (size.width - w) / 2
  let y = (size.height - h) / 2
  @geom.Region::new(x, y, w, h)
}

///|
fn Backdrop::bg_row(
  self : Backdrop,
  row : Int32,
  width : Int32,
) -> @strip.Strip {
  let raw = if row >= 0 && row < self.background.length() {
    self.background[row].pad_to(width, @style.default).crop(0, width)
  } else {
    @strip.Strip::blank(width, @style.default)
  }
  if self.open {
    dim_strip(raw, factor=self.dim_factor)
  } else {
    raw
  }
}

///|
pub impl Widget for Backdrop with fn render_line(self, row, size) {
  let base = self.bg_row(row, size.width)
  if !self.open {
    return base
  }
  let rect = self.dialog_rect(size)
  if row < rect.y || row >= rect.y + rect.height {
    return base
  }
  let dsize = @geom.Size::new(rect.width, rect.height)
  let fg = self.dialog
    .render_line(row - rect.y, dsize)
    .pad_to(rect.width, @style.default)
  @strip.Strip::join([
    base.crop(0, rect.x),
    fg,
    base.crop(rect.x + rect.width, size.width),
  ])
}

///|
pub impl Widget for Backdrop with fn hint(_self, size) {
  size
}

///|
pub impl Widget for Backdrop with fn handle(self, ctx, msg) {
  if !self.open {
    return false
  }
  let rect = self.dialog_rect(ctx.size)
  let dsize = @geom.Size::new(rect.width, rect.height)
  match msg {
    Key(key) =>
      match key.code {
        Escape if self.dismiss_on_esc => {
          self.open = false
          ctx.emit(Dismissed(id=ctx.id))
          ctx.repaint()
          true
        }
        Tab | BackTab => {
          // Focus trap: forward inside modal and swallow so outer ring cannot escape.
          let inner = Ctx::new(ctx.id, dsize, focused=true)
          let _ = self.dialog.handle(inner, msg)
          ctx.repaint()
          true
        }
        _ => {
          let inner = Ctx::new(ctx.id, dsize, focused=true)
          let _ = self.dialog.handle(inner, msg)
          for out in inner.asked() {
            ctx.emit(out)
          }
          // Swallow every key while modal is open so background never sees it.
          true
        }
      }
    Mouse(m) => {
      let inside = m.x >= rect.x &&
        m.x < rect.x + rect.width &&
        m.y >= rect.y &&
        m.y < rect.y + rect.height
      if inside {
        let local_m : @event.Mouse = { ..m, x: m.x - rect.x, y: m.y - rect.y, }
        let inner = Ctx::new(ctx.id, dsize, focused=true)
        let _ = self.dialog.handle(inner, Mouse(local_m))
        for out in inner.asked() {
          ctx.emit(out)
        }
        true
      } else {
        if m.kind == @event.MouseKind::Down && self.dismiss_on_click {
          self.open = false
          ctx.emit(Dismissed(id=ctx.id))
          ctx.repaint()
        }
        // Isolate background from clicks and wheel scrolling.
        true
      }
    }
    _ => true
  }
}

///|
pub impl Widget for Backdrop with fn focusable(self) {
  self.open
}

///|
pub impl Widget for Backdrop with fn caret(self, size) {
  if !self.open {
    return None
  }
  let rect = self.dialog_rect(size)
  match self.dialog.caret(@geom.Size::new(rect.width, rect.height)) {
    Some((pos, style)) =>
      Some(({ x: pos.x + rect.x, y: pos.y + rect.y, }, style))
    None => None
  }
}

///|
pub extend Backdrop with Widget::{caret, focusable, handle, hint, render_line}
