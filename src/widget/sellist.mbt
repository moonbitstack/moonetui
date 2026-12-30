// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
#derive(Eq, Debug)
pub(all) struct Selection {
  prompt : String
  value : String
  initial : Bool
  disabled : Bool
}

///|
pub fn Selection::new(
  prompt : String,
  value : String,
  initial_state~ : Bool = false,
  disabled~ : Bool = false,
) -> Selection {
  { prompt, value, initial: initial_state, disabled, }
}

///|
#derive(Eq, Debug)
pub struct SelectionList {
  mut options : Array[Selection]
  mut states : Array[Bool]
  mut highlighted : Int32
  mut hover : Int32
  mut offset : Int32
  mut seen : Int32
  mut follow : Bool
  mut focused : Bool
  style : @style.Style
  highlight : @style.Style
  blurred_highlight : @style.Style
  disabled_style : @style.Style
  selected_style : @style.Style
  unselected_style : @style.Style
}

///|
pub fn SelectionList::new(
  options~ : Array[Selection] = [],
  style~ : @style.Style = @style.Style::new(),
  highlight~ : @style.Style = @style.Style::new(reverse=true),
  blurred_highlight~ : @style.Style = @style.Style::new(dim=true, reverse=true),
  disabled_style~ : @style.Style = @style.Style::new(dim=true),
  selected_style~ : @style.Style = @style.Style::new(fg=@style.green),
  unselected_style~ : @style.Style = @style.Style::new(dim=true),
) -> SelectionList {
  let list : SelectionList = {
    options: [],
    states: [],
    highlighted: -1,
    hover: -1,
    offset: 0,
    seen: 0,
    follow: true,
    focused: false,
    style,
    highlight,
    blurred_highlight,
    disabled_style,
    selected_style,
    unselected_style,
  }
  list.set_options(options)
  list
}

///|
pub fn SelectionList::options(self : SelectionList) -> Array[Selection] {
  self.options
}

///|
pub fn SelectionList::highlighted(self : SelectionList) -> Int32 {
  if self.highlighted >= 0 && self.highlighted < self.options.length() {
    self.highlighted
  } else {
    -1
  }
}

///|
pub fn SelectionList::set_options(
  self : SelectionList,
  options : Array[Selection],
) -> Unit {
  self.options = options
  let states : Array[Bool] = []
  for option in options {
    states.push(option.initial)
  }
  self.states = states
  self.highlighted = -1
  self.hover = -1
  self.offset = 0
  self.first()
}

///|
pub fn SelectionList::selected(self : SelectionList) -> Array[String] {
  let out : Array[String] = []
  for i in 0..<self.options.length() {
    if self.states[i] {
      out.push(self.options[i].value)
    }
  }
  out
}

///|
pub fn SelectionList::is_selected(self : SelectionList, index : Int32) -> Bool {
  if index < 0 || index >= self.states.length() {
    return false
  }
  self.states[index]
}

///|
pub fn SelectionList::set_selected(
  self : SelectionList,
  index : Int32,
  selected : Bool,
) -> Unit {
  if index < 0 || index >= self.states.length() {
    return
  }
  if self.states[index] != selected {
    self.states[index] = selected
  }
}

///|
pub fn SelectionList::toggle(self : SelectionList, index : Int32) -> Unit {
  if index < 0 || index >= self.states.length() {
    return
  }
  self.states[index] = !self.states[index]
}

///|
pub fn SelectionList::toggle_all(self : SelectionList) -> Unit {
  for i in 0..<self.states.length() {
    self.states[i] = !self.states[i]
  }
}

///|
pub fn SelectionList::select_all(self : SelectionList) -> Unit {
  for i in 0..<self.states.length() {
    self.states[i] = true
  }
}

///|
pub fn SelectionList::deselect_all(self : SelectionList) -> Unit {
  for i in 0..<self.states.length() {
    self.states[i] = false
  }
}

///|
pub impl Widget for SelectionList with fn render_line(self, row, size) {
  self.scroll_to_fit(size.height)
  let index = self.offset + row
  if size.width <= 0 || index < 0 || index >= self.options.length() {
    return @strip.Strip::blank(size.width, self.style)
  }
  let option = self.options[index]
  let button = if option.disabled {
    self.disabled_style
  } else if self.states[index] {
    self.selected_style
  } else {
    self.unselected_style
  }
  let prompt_width = size.width - 4
  let prompt_style = if option.disabled {
    self.disabled_style
  } else if index == self.highlighted {
    if self.focused {
      self.highlight
    } else {
      self.blurred_highlight
    }
  } else if index == self.hover && self.hover != self.highlighted {
    self.unselected_style
  } else {
    self.style
  }
  let prompt = if prompt_width <= 0 {
    @strip.Strip::empty()
  } else {
    align_line(
      clip_to(option.prompt, prompt_width),
      prompt_width,
      Left,
      prompt_style,
    )
  }
  @strip.Strip::join([
    @strip.Strip::of("▐", self.style),
    @strip.Strip::of("X", button),
    @strip.Strip::of("▌", self.style),
    @strip.Strip::of(" ", self.style),
    prompt,
  ])
}

///|
pub impl Widget for SelectionList with fn hint(self, _size) {
  let mut widest = 4
  for option in self.options {
    let cells = @strip.str_cells(option.prompt) + 4
    if cells > widest {
      widest = cells
    }
  }
  @geom.Size::new(widest, self.options.length())
}
