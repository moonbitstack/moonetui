// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn InputBox::key(self : InputBox, ctx : Ctx, key : @event.Key) -> Bool {
  if !key.mods.is_none() {
    return false
  }
  match key.code {
    Tab | Left | Right | Up | Down =>
      if self.buttons.length() == 0 {
        false
      } else {
        let step = match key.code {
          Left | Up => -1
          _ => 1
        }
        let count = self.buttons.length()
        self.highlighted = (self.highlighted + step + count) % count
        ctx.repaint()
        true
      }
    Enter => {
      self.choose(self.highlighted, ctx)
      true
    }
    Escape => {
      self.choose(self.buttons.length() - 1, ctx)
      true
    }
    _ => {
      let inner_w = at_least_zero(ctx.size.width - 2)
      let took = self.feed_field(ctx, inner_w, Key(key))
      if took {
        ctx.repaint()
      }
      took
    }
  }
}

///|
/// Answer with `index`: what the field held is read with `text`.
fn InputBox::choose(self : InputBox, index : Int32, ctx : Ctx) -> Unit {
  if index < 0 || index >= self.buttons.length() {
    return
  }
  self.answered = index
  ctx.emit(Selected(id=ctx.id, index~))
  ctx.emit(Dismissed(id=ctx.id))
  ctx.repaint()
}

///|
/// The top or bottom edge of a dialog, with its title let into the top one.
fn frame_edge(
  size : @geom.Size,
  title : String,
  style : @style.Style,
  title_style : @style.Style,
  top~ : Bool,
) -> @strip.Strip {
  let start = if top { thin.top_left } else { thin.bottom_left }
  let end = if top { thin.top_right } else { thin.bottom_right }
  let edge = if top { thin.top } else { thin.bottom }
  if size.width < 2 {
    return @strip.Strip::of(start, style)
  }
  let span = size.width - 2
  if !top || title.length() == 0 {
    return @strip.Strip::of(start + repeat_glyph(edge, span) + end, style)
  }
  let label = " " + title + " "
  if @strip.str_cells(label) >= span {
    return @strip.Strip::join([
      @strip.Strip::of(start, style),
      @strip.Strip::of(clip_to(title, span), title_style).pad_to(
        span, title_style,
      ),
      @strip.Strip::of(end, style),
    ])
  }
  let slack = span - @strip.str_cells(label)
  @strip.Strip::of(
    start +
    repeat_glyph(edge, slack / 2) +
    label +
    repeat_glyph(edge, slack - slack / 2) +
    end,
    style,
  )
}

///|
/// Where each button starts and ends on its row, and how far in the row of
/// them sits.
fn button_layout(
  buttons : Array[String],
  width : Int32,
) -> (Int32, Array[(Int32, Int32)]) {
  let spans : Array[(Int32, Int32)] = []
  let mut at = 0
  for i in 0..<buttons.length() {
    if i > 0 {
      at = at + 2
    }
    let span = @strip.str_cells(buttons[i]) + 2
    spans.push((at, at + span))
    at = at + span
  }
  let left = if at < width { (width - at) / 2 } else { 0 }
  (left, spans)
}

///|
fn button_row(
  buttons : Array[String],
  highlighted : Int32,
  width : Int32,
  style : @style.Style,
  highlight : @style.Style,
) -> @strip.Strip {
  let (left, spans) = button_layout(buttons, width)
  let segs : Array[@strip.Strip] = [@strip.Strip::blank(left, style)]
  let mut at = 0
  for i in 0..<buttons.length() {
    let (start, _) = spans[i]
    segs.push(@strip.Strip::blank(at_least_zero(start - at), style))
    segs.push(
      @strip.Strip::of(
        " " + buttons[i] + " ",
        if i == highlighted {
          highlight
        } else {
          style
        },
      ),
    )
    at = spans[i].1
  }
  segs.push(@strip.Strip::blank(at_least_zero(width - at - left), style))
  @strip.Strip::join(segs)
}

///|
/// The button under `x` on a row `width` wide, if there is one.
fn button_at(buttons : Array[String], width : Int32, x : Int32) -> Int32? {
  let (left, spans) = button_layout(buttons, width)
  for i in 0..<spans.length() {
    let (start, end) = spans[i]
    if x >= left + start && x < left + end {
      return Some(i)
    }
  }
  None
}

///|
fn button_width(buttons : Array[String]) -> Int32 {
  let mut total = 0
  for i in 0..<buttons.length() {
    if i > 0 {
      total = total + 2
    }
    total = total + @strip.str_cells(buttons[i]) + 2
  }
  total
}

///|
fn widest_line(text : String) -> Int32 {
  let mut widest = 0
  for line in split_lines(text) {
    let cells = @strip.str_cells(line)
    if cells > widest {
      widest = cells
    }
  }
  widest
}

///|
/// Words wrapped to `width`, a line at a time, so nothing is cut mid-word
/// while it still fits.
fn wrap_words(text : String, width : Int32) -> Array[String] {
  let out : Array[String] = []
  if width <= 0 {
    return out
  }
  for line in split_lines(text) {
    let words = split_words(line)
    if words.length() == 0 {
      out.push("")
      continue
    }
    let mut current = ""
    for word in words {
      let alone = @strip.str_cells(word)
      if current.length() == 0 {
        current = if alone <= width { word } else { clip_to(word, width) }
        continue
      }
      if @strip.str_cells(current) + 1 + alone <= width {
        current = current + " " + word
      } else {
        out.push(current)
        current = if alone <= width { word } else { clip_to(word, width) }
      }
    }
    out.push(current)
  }
  out
}

///|
fn split_words(text : String) -> Array[String] {
  let out : Array[String] = []
  let mut at = 0
  while at < text.length() {
    let mut end = at
    while end < text.length() && text[end] != ' ' {
      end = end + 1
    }
    if end > at {
      out.push(text[at:end].to_owned())
    }
    at = end + 1
  }
  out
}

///|
pub extend DialogKind with Debug::{to_repr}

///|
pub extend DialogKind with Eq::{not_equal, equal}

///|
pub extend MessageBox with Widget::{focusable, handle, hint, render_line}

///|
pub extend InputBox with Widget::{focusable, handle, hint, render_line}
