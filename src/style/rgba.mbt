// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Convert a `@moonrgba.Color` into an RGB terminal `Colour`.
pub fn Colour::from_rgba(c : @moonrgba.Color) -> Colour {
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
