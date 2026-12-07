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
    | @ui.Spacer(..) => {
      ignore(pal)
      ("", false)
    }
  }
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
) -> Unit {
  if rows_out.length() >= max_rows {
    return
  }
  let is_focused = focused == Some(node.id)
  let is_hovered = hovered == Some(node.id)
  let (line, interactive) = render_node_line(node, is_focused, is_hovered, pal)
  if !line.is_empty() {
    let y = rows_out.length()
    let fg = match node.style.fg {
      Some(c) => rgba_to_colour(c)
      None => rgba_to_colour(pal.text)
    }
    let bg = match node.style.bg {
      Some(c) => rgba_to_colour(c)
      None => base_style.bg
    }
    let row_style = @style.Style::new(
      fg~,
      bg~,
      bold=node.style.bold || is_focused,
      dim=node.style.dim || node.disabled,
      reverse=is_focused,
    )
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
  )
  let cell_grid = strips_to_cell_grid(rows_out, cols)
  let frame = @spec.Frame::new(vp, background=pal.bg, cells=Some(cell_grid))
  (frame, boxes_out)
}
