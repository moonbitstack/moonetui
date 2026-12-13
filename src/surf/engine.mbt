// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Character-cell layout engine implementing `@ui.LayoutEngine` for terminal targets.
pub struct EtuiEngine {
  base_style : @style.Style
}

///|
/// Create a terminal cell layout engine with an optional base style.
pub fn EtuiEngine::new(
  base_style~ : @style.Style = @style.default,
) -> EtuiEngine {
  { base_style, }
}

///|
fn render_node_line(
  node : @ui.RenderNode,
  focused : Bool,
  hovered : Bool,
  pal : @ui.Palette,
) -> (String, Bool) {
  let prefix = if focused { "> " } else if hovered { "* " } else { "  " }
  match node.kind {
    @ui.Heading(text~, ..) => (text, false)
    @ui.Text(s) => (s, false)
    @ui.Button(label) => ("\{prefix}[\{label}]", true)
    @ui.Checkbox(label~, checked~) => {
      let mark = if checked { "x" } else { " " }
      ("\{prefix}[\{mark}] \{label}", true)
    }
    @ui.Radio(label~, selected~) => {
      let mark = if selected { "*" } else { " " }
      ("\{prefix}(\{mark}) \{label}", true)
    }
    @ui.Switch(checked~) =>
      ("\{prefix}" + (if checked { "[ON ]" } else { "[OFF]" }), true)
    @ui.Input(value~, placeholder~) => {
      let shown = if value.is_empty() { placeholder } else { value }
      ("\{prefix}> \{shown}", true)
    }
    @ui.TextArea(value~, ..) => ("\{prefix}| \{value}", true)
    @ui.Slider(value~, low~, high~) =>
      ("\{prefix}Slider(\{value}/[\{low}..\{high}])", true)
    @ui.Select(items~, selected~) => {
      let cur = if selected >= 0 && selected < items.length() {
        items[selected]
      } else {
        ""
      }
      ("\{prefix}< \{cur} >", true)
    }
    @ui.List(items~, selected~) => {
      let cur = if selected >= 0 && selected < items.length() {
        items[selected]
      } else {
        ""
      }
      ("\{prefix}List(\{items.length()}): \{cur}", true)
    }
    @ui.Table(headers~, rows~, ..) =>
      ("\{prefix}Table(\{headers.length()}x\{rows.length()})", true)
    @ui.Progress(fraction~, label~) => {
      let pct = (fraction * 100.0).to_int()
      ("\{label} \{pct}%", false)
    }
    @ui.Spinner(label~, ..) => ("* \{label}", false)
    @ui.Badge(s) => ("[\{s}]", false)
    @ui.Link(label~, ..) => ("\{prefix}<\{label}>", true)
    @ui.Separator => ("----------------", false)
    @ui.Tabs(labels~, active~) => {
      let cur = if active >= 0 && active < labels.length() {
        labels[active]
      } else {
        ""
      }
      ("\{prefix}Tabs: \{cur}", true)
    }
    @ui.Panel(title~) => ("-- \{title} --", false)
    @ui.Modal(title~, ..) => ("[Modal: \{title}]", false)
    @ui.ColorPicker(color~) => ("\{prefix}Color(\{color})", true)
    @ui.CanvasSlot(id~) => ("[Canvas: \{id}]", false)
    @ui.Pass3DSlot(id~, ..) => ("[3D: \{id}]", false)
    @ui.Empty
    | @ui.Row
    | @ui.Column
    | @ui.Grid(..)
    | @ui.Scroll
    | @ui.Split(..)
    | @ui.Image(..)
    | @ui.Spacer(..)
    | @ui.Custom(_) => {
      ignore(pal)
      ("", false)
    }
  }
}

///|
fn node_style(
  node : @ui.RenderNode,
  pal : @ui.Palette,
  base_style : @style.Style,
  is_focused : Bool,
) -> @style.Style {
  let fg = match node.style.fg {
    Some(c) => rgba_to_colour(c)
    None => rgba_to_colour(pal.text)
  }
  let bg = match node.style.bg {
    Some(c) => rgba_to_colour(c)
    None => base_style.bg
  }
  @style.Style::new(
    fg~,
    bg~,
    bold=node.style.bold || is_focused,
    dim=node.style.dim || node.disabled,
    reverse=is_focused,
  )
}

///|
fn render_row_node(
  node : @ui.RenderNode,
  cols : Int32,
  pal : @ui.Palette,
  focused : @ui.NodeId?,
  hovered : @ui.NodeId?,
  base_style : @style.Style,
  rows_out : Array[@strip.Strip],
  boxes_out : Array[@ui.HitBox],
) -> Unit {
  let y = rows_out.length()
  let segs : Array[@strip.Strip] = []
  let mut col_x = 0
  for i in 0..<node.children.length() {
    if col_x >= cols {
      break
    }
    let child = node.children[i]
    let is_focused = focused == Some(child.id)
    let is_hovered = hovered == Some(child.id)
    let (line, interactive) = render_node_line(
      child, is_focused, is_hovered, pal,
    )
    if line.is_empty() {
      continue
    }
    if i > 0 && col_x > 0 && col_x < cols {
      segs.push(@strip.Strip::blank(1, base_style))
      col_x = col_x + 1
    }
    let st = node_style(child, pal, base_style, is_focused)
    let avail = cols - col_x
    let raw_strip = @strip.Strip::of(line, st)
    let seg_w = if raw_strip.cell_length() > avail {
      avail
    } else {
      raw_strip.cell_length()
    }
    let fitted = raw_strip.crop(0, seg_w)
    segs.push(fitted)
    if (interactive || child.focusable) && seg_w > 0 {
      let rect = @moonmath.Rect::new(
        @moonmath.Vec2::new(
          Float::from_double((col_x * 8).to_double()),
          Float::from_double((y * 16).to_double()),
        ),
        @moonmath.Vec2::new(
          Float::from_double(((col_x + seg_w) * 8).to_double()),
          Float::from_double(((y + 1) * 16).to_double()),
        ),
      )
      boxes_out.push({
        id: child.id,
        bounds: rect,
        focusable: child.focusable || interactive,
        disabled: child.disabled,
      })
    }
    col_x = col_x + seg_w
  }
  if !segs.is_empty() {
    rows_out.push(@strip.Strip::join(segs).pad_to(cols, base_style))
  }
}

///|

///|
priv struct CustomDraw {
  widget : &@ui.Widget
  row : Int32
  height : Int32
  focused : Bool
  hovered : Bool
}

///|
fn flatten_node(
  node : @ui.RenderNode,
  cols : Int32,
  max_rows : Int32,
  pal : @ui.Palette,
  focused : @ui.NodeId?,
  hovered : @ui.NodeId?,
  base_style : @style.Style,
  rows_out : Array[@strip.Strip],
  boxes_out : Array[@ui.HitBox],
  custom_out : Array[CustomDraw],
  sem_out : Array[@spec.SemanticNode],
) -> Unit {
  if rows_out.length() >= max_rows {
    return
  }
  match node.kind {
    @ui.Modal(open=false, ..) => return
    @ui.Spacer(height~, ..) => {
      if height >= 16.0 {
        rows_out.push(@strip.Strip::blank(cols, base_style))
      }
      return
    }
    @ui.Row => {
      render_row_node(
        node, cols, pal, focused, hovered, base_style, rows_out, boxes_out,
      )
      return
    }
    @ui.Custom(w) => {
      let is_focused = focused == Some(node.id)
      let is_hovered = hovered == Some(node.id)
      let (_, ch) = w.measure((cols * 8).to_double())
      let raw_rows = (ch / 16.0).ceil().to_int()
      let avail_rows = max_rows - rows_out.length()
      let row_h = if raw_rows < 1 {
        1
      } else if raw_rows > avail_rows {
        avail_rows
      } else {
        raw_rows
      }
      let start_row = rows_out.length()
      for _ in 0..<row_h {
        rows_out.push(@strip.Strip::blank(cols, base_style))
      }
      let rect = @moonmath.Rect::new(
        @moonmath.Vec2::new(
          Float::from_double(0.0),
          Float::from_double((start_row * 16).to_double()),
        ),
        @moonmath.Vec2::new(
          Float::from_double((cols * 8).to_double()),
          Float::from_double(((start_row + row_h) * 16).to_double()),
        ),
      )
      if node.focusable {
        boxes_out.push({
          id: node.id,
          bounds: rect,
          focusable: node.focusable,
          disabled: node.disabled,
        })
      }
      custom_out.push({
        widget: w,
        row: start_row,
        height: row_h,
        focused: is_focused,
        hovered: is_hovered,
      })
      sem_out.push(w.semantic(node.id, rect, is_focused, is_hovered))
      return
    }
    _ => ()
  }
  let is_focused = focused == Some(node.id)
  let is_hovered = hovered == Some(node.id)
  let (line, interactive) = render_node_line(node, is_focused, is_hovered, pal)
  if !line.is_empty() {
    let y = rows_out.length()
    let row_style = node_style(node, pal, base_style, is_focused)
    let strip = @strip.Strip::of(line, row_style).pad_to(cols, row_style)
    rows_out.push(strip)
    if interactive || node.focusable {
      let rect = @moonmath.Rect::new(
        @moonmath.Vec2::new(
          Float::from_double(0.0),
          Float::from_double((y * 16).to_double()),
        ),
        @moonmath.Vec2::new(
          Float::from_double((cols * 8).to_double()),
          Float::from_double(((y + 1) * 16).to_double()),
        ),
      )
      boxes_out.push({
        id: node.id,
        bounds: rect,
        focusable: node.focusable || interactive,
        disabled: node.disabled,
      })
    }
  }
  for child in node.children {
    flatten_node(
      child, cols, max_rows, pal, focused, hovered, base_style, rows_out, boxes_out,
      custom_out, sem_out,
    )
  }
}

///|
pub impl @ui.LayoutEngine for EtuiEngine with fn render(
  self,
  root,
  vp,
  pal,
  focused,
  hovered,
) {
  let cols = if vp.cols > 0 { vp.cols } else { 80 }
  let max_rows = if vp.rows > 0 { vp.rows } else { 24 }
  let rows_out : Array[@strip.Strip] = []
  let boxes_out : Array[@ui.HitBox] = []
  let custom_out : Array[CustomDraw] = []
  let sem_out : Array[@spec.SemanticNode] = []
  flatten_node(
    root,
    cols,
    max_rows,
    pal,
    focused,
    hovered,
    self.base_style,
    rows_out,
    boxes_out,
    custom_out,
    sem_out,
  )
  let cell_grid = strips_to_cell_grid(rows_out, cols)
  for item in custom_out {
    item.widget.draw_cells(
      cell_grid,
      0,
      item.row,
      cols,
      item.height,
      pal,
      item.focused,
      item.hovered,
    )
  }
  let frame = @spec.Frame::new(
    vp,
    background=pal.bg,
    semantic=sem_out,
    cells=Some(cell_grid),
  )
  (frame, boxes_out)
}
