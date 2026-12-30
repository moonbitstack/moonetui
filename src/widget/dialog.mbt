// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// What a message box is telling the user, which sets the mark beside the
/// text and the colour it is drawn in.
#derive(Eq, Debug)
pub(all) enum DialogKind {
  Info
  Question
  Warning
  Error
}

///|
pub fn DialogKind::mark(self : DialogKind) -> String {
  match self {
    Info => "i"
    Question => "?"
    Warning => "!"
    Error => "×"
  }
}

///|
pub fn DialogKind::style(self : DialogKind) -> @style.Style {
  match self {
    Info => @style.Style::new(fg=@style.cyan, bold=true)
    Question => @style.Style::new(fg=@style.blue, bold=true)
    Warning => @style.Style::new(fg=@style.yellow, bold=true)
    Error => @style.Style::new(fg=@style.red, bold=true)
  }
}

///|
/// The buttons a dialog usually carries, as labels.
pub let ok : Array[String] = ["OK"]

///|
pub let ok_cancel : Array[String] = ["OK", "Cancel"]

///|
pub let yes_no : Array[String] = ["Yes", "No"]

///|
pub let yes_no_cancel : Array[String] = ["Yes", "No", "Cancel"]

///|
/// A message and a row of buttons inside a frame with a title: the dialog a
/// program puts up to ask something and wait for the answer.
///
/// The keys are the arrows to move between the buttons, Enter to take the one
/// highlighted, the first letter of a button's label to take it, and Escape
/// to close without answering.
pub struct MessageBox {
  mut title : String
  mut message : String
  kind : DialogKind
  buttons : Array[String]
  mut highlighted : Int32
  mut answered : Int32
  mut focused : Bool
  style : @style.Style
  border_style : @style.Style
  title_style : @style.Style
  highlight : @style.Style
}

///|
pub fn MessageBox::new(
  title~ : String = "",
  message~ : String = "",
  kind~ : DialogKind = Info,
  buttons~ : Array[String] = ok,
  style~ : @style.Style = @style.default,
  border_style~ : @style.Style = @style.default,
  title_style~ : @style.Style = @style.Style::new(bold=true),
  highlight~ : @style.Style = @style.Style::new(reverse=true),
) -> MessageBox {
  {
    title,
    message,
    kind,
    buttons,
    highlighted: 0,
    answered: -1,
    focused: false,
    style,
    border_style,
    title_style,
    highlight,
  }
}

///|
pub fn MessageBox::set_message(self : MessageBox, message : String) -> Unit {
  self.message = message
}

///|
pub fn MessageBox::set_title(self : MessageBox, title : String) -> Unit {
  self.title = title
}

///|
/// The button taken, if any has been.
pub fn MessageBox::chosen(self : MessageBox) -> Int32? {
  if self.answered >= 0 && self.answered < self.buttons.length() {
    Some(self.answered)
  } else {
    None
  }
}

///|
pub fn MessageBox::is_answered(self : MessageBox) -> Bool {
  self.answered >= 0
}

///|
/// The label of the button taken, which is what a caller usually tests.
pub fn MessageBox::label(self : MessageBox) -> String? {
  match self.chosen() {
    Some(index) => Some(self.buttons[index])
    None => None
  }
}

///|
pub fn MessageBox::highlighted(self : MessageBox) -> Int32 {
  if self.buttons.length() == 0 {
    -1
  } else {
    self.highlighted
  }
}

///|
pub impl Widget for MessageBox with fn render_line(self, row, size) {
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
  let body = if inner_h > 0 && at == inner_h - 1 {
    button_row(
      self.buttons,
      self.highlighted,
      inner_w,
      self.style,
      self.highlight,
    )
  } else {
    let lines = self.lines(inner_w - 2)
    if at >= 0 && at < lines.length() {
      let lead = if at == 0 {
        @strip.Strip::of(self.kind.mark() + " ", self.kind.style())
      } else {
        @strip.Strip::blank(2, self.style)
      }
      @strip.Strip::join([lead, @strip.Strip::of(lines[at], self.style)]).pad_to(
        inner_w,
        self.style,
      )
    } else {
      @strip.Strip::blank(inner_w, self.style)
    }
  }
  @strip.Strip::join([
    @strip.Strip::of("│", self.border_style),
    body.pad_to(inner_w, self.style),
    @strip.Strip::of("│", self.border_style),
  ])
}

///|
pub impl Widget for MessageBox with fn hint(self, size) {
  let buttons = button_width(self.buttons)
  let widest = widest_line(self.message)
  let wanted = (if widest > buttons { widest } else { buttons }) + 6
  let width = if wanted < size.width { wanted } else { size.width }
  let lines = wrap_words(self.message, at_least_zero(width - 4)).length()
  @geom.Size::new(width, smallest(lines + 4, size.height))
}

///|
pub impl Widget for MessageBox with fn handle(self, ctx, msg) {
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
          let inner_w = at_least_zero(ctx.size.width - 2)
          if ctx.size.height >= 3 && mouse.y == ctx.size.height - 2 {
            match button_at(self.buttons, inner_w, mouse.x - 1) {
              Some(index) => self.choose(index, ctx)
              None => ()
            }
          }
          true
        }
        _ => false
      }
    _ => false
  }
}

///|
pub impl Widget for MessageBox with fn focusable(_self) {
  true
}

///|
fn MessageBox::key(self : MessageBox, ctx : Ctx, key : @event.Key) -> Bool {
  if !key.mods.is_none() {
    return false
  }
  match key.code {
    Left | Up => self.move_to(self.highlighted - 1, ctx)
    Right | Down | Tab => self.move_to(self.highlighted + 1, ctx)
    Enter | Char(32) => {
      self.choose(self.highlighted, ctx)
      true
    }
    Escape => {
      ctx.emit(Dismissed(id=ctx.id))
      true
    }
    Char(code) =>
      match code.to_char() {
        Some(letter) => self.by_letter(letter.to_string(), ctx)
        None => false
      }
    _ => false
  }
}
