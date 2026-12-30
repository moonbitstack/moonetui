// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Convert a `@moonrgba.Color` into a terminal `Colour`.
/// `@moonrgba.Color::current()` maps to `Colour::Default`.
pub fn Colour::from_rgba(c : @moonrgba.Color) -> Colour {
  if c.is_current() {
    return Default
  }
  let (r, g, b) = c.rgb8()
  Colour::rgb(r, g, b)
}

///|
/// Convert a `Colour` into `@moonrgba.Color`, returning `None` for `Default`.
pub fn Colour::to_rgba(self : Colour) -> @moonrgba.Color? {
  match self.to_rgb() {
    Some((r, g, b)) => Some(@moonrgba.Color::rgb(r, g, b))
    None => None
  }
}

///|
/// Convert a `Colour` into `@moonrgba.Color`, using `Color::current()` for `Default`.
pub fn Colour::to_color(self : Colour) -> @moonrgba.Color {
  match self.to_rgba() {
    Some(c) => c
    None => @moonrgba.Color::current()
  }
}

///|
/// Build a `Style` from `@moonrgba.Color` foreground and background carriers.
pub fn Style::from_rgba(
  fg~ : @moonrgba.Color = @moonrgba.Color::current(),
  bg~ : @moonrgba.Color = @moonrgba.Color::current(),
  bold~ : Bool = false,
  dim~ : Bool = false,
  italic~ : Bool = false,
  underline~ : Bool = false,
  blink~ : Bool = false,
  reverse~ : Bool = false,
  strike~ : Bool = false,
) -> Style {
  Style::new(
    fg=Colour::from_rgba(fg),
    bg=Colour::from_rgba(bg),
    bold~,
    dim~,
    italic~,
    underline~,
    blink~,
    reverse~,
    strike~,
  )
}

///|
/// Foreground colour as `@moonrgba.Color` (`Color::current()` for `Default`).
pub fn Style::fg_color(self : Style) -> @moonrgba.Color {
  self.fg.to_color()
}

///|
/// Background colour as `@moonrgba.Color` (`Color::current()` for `Default`).
pub fn Style::bg_color(self : Style) -> @moonrgba.Color {
  self.bg.to_color()
}

///|
/// Return a copy of `self` with its foreground set from a `@moonrgba.Color`.
pub fn Style::with_fg_color(self : Style, fg : @moonrgba.Color) -> Style {
  { ..self, fg: Colour::from_rgba(fg), }
}

///|
/// Return a copy of `self` with its background set from a `@moonrgba.Color`.
pub fn Style::with_bg_color(self : Style, bg : @moonrgba.Color) -> Style {
  { ..self, bg: Colour::from_rgba(bg), }
}

///|
/// Resolve `colour` through this palette as a `@moonrgba.Color`.
pub fn Palette::color(self : Palette, colour : Colour) -> @moonrgba.Color {
  match self.rgb(colour) {
    Some((r, g, b)) => @moonrgba.Color::rgb(r, g, b)
    None => @moonrgba.Color::current()
  }
}
