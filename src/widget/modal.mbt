// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Take the first button whose label starts with this letter.
fn MessageBox::by_letter(self : MessageBox, letter : String, ctx : Ctx) -> Bool {
  let needle = letter.to_lower()
  for i in 0..<self.buttons.length() {
    if self.buttons[i].length() > 0 &&
      self.buttons[i].to_lower().exact_view(start=0, end=1) == needle {
      self.choose(i, ctx)
      return true
    }
  }
  false
}

///|
fn MessageBox::move_to(self : MessageBox, index : Int32, ctx : Ctx) -> Bool {
  let count = self.buttons.length()
  if count == 0 {
    return false
  }
  let next = constrain(index, 0, count - 1)
  if next == self.highlighted {
    return true
  }
  self.highlighted = next
  ctx.repaint()
  true
}

///|
/// Answer with `index` and say so: the button taken, then that the dialog is
/// done.
fn MessageBox::choose(self : MessageBox, index : Int32, ctx : Ctx) -> Unit {
  if index < 0 || index >= self.buttons.length() {
    return
  }
  self.answered = index
  ctx.emit(Selected(id=ctx.id, index~))
  ctx.emit(Dismissed(id=ctx.id))
  ctx.repaint()
}

///|
fn MessageBox::lines(self : MessageBox, width : Int32) -> Array[String] {
  wrap_words(self.message, width)
}

///|
/// A prompt, a one-line field and a row of buttons: the dialog that asks for
/// a string.
///
/// Typing goes to the field, whatever button is highlighted; the arrows and
/// Tab move between the buttons, Enter takes the one highlighted and Escape
/// takes the last.
pub struct InputBox {
  mut title : String
  mut prompt : String
  field : Input
  buttons : Array[String]
  mut highlighted : Int32
  mut answered : Int32
  style : @style.Style
  border_style : @style.Style
  title_style : @style.Style
  highlight : @style.Style
}

///|
pub fn InputBox::new(
  title~ : String = "",
  prompt~ : String = "",
  value~ : String = "",
  buttons~ : Array[String] = ok_cancel,
  style~ : @style.Style = @style.default,
  border_style~ : @style.Style = @style.default,
  title_style~ : @style.Style = @style.Style::new(bold=true),
  highlight~ : @style.Style = @style.Style::new(reverse=true),
) -> InputBox {
  let field = Input::new(style~)
  if value.length() > 0 {
    field.set(value)
  }
  {
    title,
    prompt,
    field,
    buttons,
    highlighted: 0,
    answered: -1,
    style,
    border_style,
    title_style,
    highlight,
  }
}

///|
pub fn InputBox::set_title(self : InputBox, title : String) -> Unit {
  self.title = title
}

///|
pub fn InputBox::set_prompt(self : InputBox, prompt : String) -> Unit {
  self.prompt = prompt
}

///|
/// What the field holds now.
pub fn InputBox::text(self : InputBox) -> String {
  self.field.text()
}

///|
pub fn InputBox::set(self : InputBox, value : String) -> Unit {
  self.field.set(value)
}

///|
/// The button taken, if any has been.
pub fn InputBox::chosen(self : InputBox) -> Int32? {
  if self.answered >= 0 && self.answered < self.buttons.length() {
    Some(self.answered)
  } else {
    None
  }
}

///|
pub fn InputBox::is_answered(self : InputBox) -> Bool {
  self.answered >= 0
}

///|
pub fn InputBox::label(self : InputBox) -> String? {
  match self.chosen() {
    Some(index) => Some(self.buttons[index])
    None => None
  }
}

///|
pub impl Widget for InputBox with fn render_line(self, row, size) {
  if size.width < 2 || size.height < 2 {
    return @strip.Strip::blank(size.width, self.style)
  }
  if row == 0 || row == size.height - 1 {
    return frame_edge(
      size,
      self.title,
      self.border_style,
      self.title_style,
      top=row == 0,
    )
  }
  let inner_w = size.width - 2
  let inner_h = size.height - 2
  let at = row - 1
  let body = if at == 0 {
    align_line(self.prompt, inner_w, Left, self.style)
  } else if inner_h > 1 && at == inner_h - 1 {
    button_row(
      self.buttons,
      self.highlighted,
      inner_w,
      self.style,
      self.highlight,
    )
  } else if inner_h > 2 && at == 1 {
    self.field.render_line(0, @geom.Size::new(inner_w, 1)).apply(self.style)
  } else {
    @strip.Strip::blank(inner_w, self.style)
  }
  @strip.Strip::join([
    @strip.Strip::of("│", self.border_style),
    body.pad_to(inner_w, self.style),
    @strip.Strip::of("│", self.border_style),
  ])
}

///|
pub impl Widget for InputBox with fn hint(_self, _size) {
  @geom.Size::new(40, 5)
}

///|
pub impl Widget for InputBox with fn handle(self, ctx, msg) {
  let inner_w = at_least_zero(ctx.size.width - 2)
  match msg {
    Mouse(mouse) =>
      match mouse.kind {
        Down => {
          ctx.emit(TakeFocus(id=ctx.id))
          if ctx.size.height >= 3 && mouse.y == ctx.size.height - 2 {
            match button_at(self.buttons, inner_w, mouse.x - 1) {
              Some(index) => self.choose(index, ctx)
              None => ()
            }
          } else {
            self.feed_field(ctx, inner_w, Focus(true)) |> ignore
            ctx.repaint()
          }
          true
        }
        _ => false
      }
    Key(key) => self.key(ctx, key)
    Paste(text) => {
      self.feed_field(ctx, inner_w, Paste(text)) |> ignore
      ctx.repaint()
      true
    }
    Focus(gained) => {
      self.feed_field(ctx, inner_w, Focus(gained)) |> ignore
      ctx.repaint()
      true
    }
    _ => false
  }
}

///|
/// Hand a message to the field and pass on what it asks for, minus its own
/// repaints, which the dialog answers with one of its own.
fn InputBox::feed_field(
  self : InputBox,
  ctx : Ctx,
  width : Int32,
  msg : Msg,
) -> Bool {
  let inner = Ctx::new(ctx.id, @geom.Size::new(width, 1), focused=true)
  let took = self.field.handle(inner, msg)
  for out in inner.asked() {
    match out {
      Repaint(..) => ()
      Changed(id~, value~) => ctx.emit(Changed(id~, value~))
      _ => ctx.emit(out)
    }
  }
  took
}

///|
pub impl Widget for InputBox with fn focusable(_self) {
  true
}
