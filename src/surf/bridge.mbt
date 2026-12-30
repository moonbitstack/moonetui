// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Convert a `moonetui` colour to `moonrgba.Color`, returning `None` for `Default`.
pub fn colour_to_rgba(c : @style.Colour) -> @moonrgba.Color? {
  match c {
    @style.Colour::Default => None
    _ =>
      match @style.palette.rgb(c) {
        Some((r, g, b)) => Some(@moonrgba.Color::rgb(r, g, b))
        None => None
      }
  }
}

///|
/// Convert a `moonrgba.Color` to an RGB `moonetui` colour.
pub fn rgba_to_colour(c : @moonrgba.Color) -> @style.Colour {
  let (r, g, b) = c.rgb8()
  @style.Colour::rgb(r, g, b)
}

///|
/// Convert a `moonetui` style into a `moonsurf` `CellStyle`.
pub fn style_to_cell_style(s : @style.Style) -> @spec.CellStyle {
  @spec.CellStyle::new(
    fg?=colour_to_rgba(s.fg),
    bg?=colour_to_rgba(s.bg),
    bold=s.attrs.bold,
    dim=s.attrs.dim,
    italic=s.attrs.italic,
    underline=s.attrs.underline,
    inverse=s.attrs.reverse,
  )
}

///|
/// Convert composed `moonetui` strip rows into a `moonsurf` `CellGrid`.
pub fn strips_to_cell_grid(
  rows : Array[@strip.Strip],
  cols : Int32,
) -> @spec.CellGrid {
  let row_count = rows.length()
  let safe_cols = if cols < 0 { 0 } else { cols }
  let grid = @spec.CellGrid::new(safe_cols, row_count)
  for y in 0..<row_count {
    let cells = @comp.cells(rows[y])
    let limit = if cells.length() < safe_cols {
      cells.length()
    } else {
      safe_cols
    }
    for x in 0..<limit {
      let cell = cells[x]
      if cell.continuation {
        continue
      }
      if cell.text == " " && cell.style == @style.default {
        continue
      }
      let width = if @strip.str_cells(cell.text) > 1 { 2 } else { 1 }
      grid.set(x, y, {
        glyph: cell.text,
        style: style_to_cell_style(cell.style),
        width,
      })
    }
  }
  grid
}

///|
/// Convert a virtual terminal `vt.Grid` into a `moonsurf` `CellGrid`.
pub fn vt_to_cell_grid(grid : @vt.Grid) -> @spec.CellGrid {
  let cols = grid.width()
  let rows = grid.height()
  let out = @spec.CellGrid::new(cols, rows)
  for y in 0..<rows {
    for x in 0..<cols {
      let cell = grid.at(x, y)
      if cell.text == "" {
        continue
      }
      let w = @strip.str_cells(cell.text)
      let width = if w > 1 { 2 } else { 1 }
      out.set(x, y, {
        glyph: cell.text,
        style: style_to_cell_style(cell.style),
        width,
      })
    }
  }
  out
}

///|
/// Build a `moonsurf` `Frame` backed by composed `moonetui` strips.
pub fn strips_to_frame(
  rows : Array[@strip.Strip],
  cols : Int32,
  title? : String,
  dark~ : Bool = true,
) -> @spec.Frame {
  let row_count = rows.length()
  let safe_cols = if cols < 0 { 0 } else { cols }
  let theme = if dark { @spec.ThemeMode::Dark } else { @spec.ThemeMode::Light }
  let vp = @spec.Viewport::new(
    (safe_cols * 8).to_double(),
    (row_count * 16).to_double(),
    cols=safe_cols,
    rows=row_count,
    theme~,
  )
  @spec.Frame::new(vp, title?, cells=strips_to_cell_grid(rows, safe_cols))
}

///|
fn to_mods(m : @spec.Modifiers) -> @event.Mods {
  { ctrl: m.ctrl, alt: m.alt, shift: m.shift, }
}

///|
fn to_cell_coord(px : Double, step : Double) -> Int32 {
  if step <= 0.0 || px <= 0.0 {
    return 0
  }
  (px / step).to_int()
}

///|
fn to_button_code(button : @spec.PointerButton?) -> Int32 {
  match button {
    Some(@spec.PointerButton::Primary) => 0
    Some(@spec.PointerButton::Middle) => 1
    Some(@spec.PointerButton::Secondary) => 2
    Some(@spec.PointerButton::Aux(n)) => n
    None => 0
  }
}

///|
fn to_key_code(k : @spec.Key, shift : Bool) -> @event.KeyCode? {
  match k {
    @spec.Key::Char(ch) => Some(@event.KeyCode::Char(ch.to_int()))
    @spec.Key::Space => Some(@event.KeyCode::Char(32))
    @spec.Key::Enter => Some(@event.KeyCode::Enter)
    @spec.Key::Escape => Some(@event.KeyCode::Escape)
    @spec.Key::Tab =>
      Some(if shift { @event.KeyCode::BackTab } else { @event.KeyCode::Tab })
    @spec.Key::Backspace => Some(@event.KeyCode::Backspace)
    @spec.Key::Delete => Some(@event.KeyCode::Delete)
    @spec.Key::Insert => Some(@event.KeyCode::Insert)
    @spec.Key::Home => Some(@event.KeyCode::Home)
    @spec.Key::End => Some(@event.KeyCode::End)
    @spec.Key::PageUp => Some(@event.KeyCode::PageUp)
    @spec.Key::PageDown => Some(@event.KeyCode::PageDown)
    @spec.Key::Up => Some(@event.KeyCode::Up)
    @spec.Key::Down => Some(@event.KeyCode::Down)
    @spec.Key::Left => Some(@event.KeyCode::Left)
    @spec.Key::Right => Some(@event.KeyCode::Right)
    @spec.Key::F(n) => Some(@event.KeyCode::F(n))
    @spec.Key::Unknown(_) => None
  }
}

///|
/// Translate a `moonsurf` input event into a `moonetui` terminal event.
pub fn from_moonsurf_event(
  ev : @spec.Event,
  cell_w~ : Double = 8.0,
  cell_h~ : Double = 16.0,
) -> @event.Event? {
  match ev {
    @spec.Event::KeyDown(key~, mods~, repeat~) => {
      ignore(repeat)
      match to_key_code(key, mods.shift) {
        Some(code) =>
          Some(@event.Event::Key(@event.Key::with_mods(code, to_mods(mods))))
        None => None
      }
    }
    @spec.Event::Text(s) =>
      if s.length() == 1 {
        match s.get_char(0) {
          Some(ch) => Some(@event.Event::Key(@event.Key::char(ch.to_int())))
          None => Some(@event.Event::Paste(s))
        }
      } else {
        Some(@event.Event::Paste(s))
      }
    @spec.Event::Pointer(kind~, x~, y~, button~, mods~) => {
      let mk = match kind {
        @spec.PointerKind::Down => @event.MouseKind::Down
        @spec.PointerKind::Up => @event.MouseKind::Up
        @spec.PointerKind::Move => @event.MouseKind::Move
        @spec.PointerKind::Cancel => return None
      }
      Some(
        @event.Event::Mouse({
          kind: mk,
          button: to_button_code(button),
          x: to_cell_coord(x, cell_w),
          y: to_cell_coord(y, cell_h),
          mods: to_mods(mods),
        }),
      )
    }
    @spec.Event::Wheel(dx~, dy~, x~, y~, mods~) => {
      let mk = if dy > 0.0 {
        @event.MouseKind::ScrollDown
      } else if dy < 0.0 {
        @event.MouseKind::ScrollUp
      } else if dx > 0.0 {
        @event.MouseKind::ScrollRight
      } else if dx < 0.0 {
        @event.MouseKind::ScrollLeft
      } else {
        return None
      }
      Some(
        @event.Event::Mouse({
          kind: mk,
          button: 0,
          x: to_cell_coord(x, cell_w),
          y: to_cell_coord(y, cell_h),
          mods: to_mods(mods),
        }),
      )
    }
    @spec.Event::Resize(vp) => Some(@event.Event::Resize(vp.cols, vp.rows))
    @spec.Event::Focus(true) => Some(@event.Event::FocusIn)
    @spec.Event::Focus(false) => Some(@event.Event::FocusOut)
    @spec.Event::Paste(s) | @spec.Event::ImeCommit(s) =>
      Some(@event.Event::Paste(s))
    @spec.Event::Touch(kind~, x~, y~, mods~, ..) => {
      let mk = match kind {
        @spec.PointerKind::Down => @event.MouseKind::Down
        @spec.PointerKind::Up => @event.MouseKind::Up
        @spec.PointerKind::Move => @event.MouseKind::Move
        @spec.PointerKind::Cancel => return None
      }
      Some(
        @event.Event::Mouse({
          kind: mk,
          button: 0,
          x: to_cell_coord(x, cell_w),
          y: to_cell_coord(y, cell_h),
          mods: to_mods(mods),
        }),
      )
    }
    @spec.Event::ImePreedit(..)
    | @spec.Event::ImeEnabled
    | @spec.Event::ImeDisabled
    | @spec.Event::DragHover(..)
    | @spec.Event::DragLeave
    | @spec.Event::FileDrop(..)
    | @spec.Event::KeyUp(_)
    | @spec.Event::KeyPhysical(..)
    | @spec.Event::PointerInput(..)
    | @spec.Event::Gesture(..)
    | @spec.Event::ThemeChanged(_)
    | @spec.Event::CloseRequested
    | @spec.Event::Tick(_) => None
  }
}
