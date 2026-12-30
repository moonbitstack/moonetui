// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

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
    @ui.Table(headers~, rows~, selected~) => {
      let is_focused = focused == Some(node.id)
      let start_row = rows_out.length()
      let hdr_style = node_style(node, pal, base_style, false)
      let hdr_text = headers.join(" │ ")
      rows_out.push(
        @strip.Strip::of(hdr_text, {
          ..hdr_style,
          attrs: { ..hdr_style.attrs, bold: true, },
        }).pad_to(cols, hdr_style),
      )
      if rows_out.length() < max_rows {
        let sep_len = if cols > 0 { cols } else { 1 }
        rows_out.push(
          @strip.Strip::of("─".repeat(sep_len), hdr_style).pad_to(
            cols, hdr_style,
          ),
        )
      }
      for i in 0..<rows.length() {
        if rows_out.length() >= max_rows {
          break
        }
        let is_sel = selected == i
        let row_st = node_style(node, pal, base_style, is_focused && is_sel)
        let mark = if is_sel { "> " } else { "  " }
        let line = mark + rows[i].join(" │ ")
        rows_out.push(@strip.Strip::of(line, row_st).pad_to(cols, row_st))
      }
      let row_h = rows_out.length() - start_row
      if row_h > 0 && node.focusable {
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
        boxes_out.push({
          id: node.id,
          bounds: rect,
          focusable: true,
          disabled: node.disabled,
        })
      }
      return
    }
    @ui.List(items~, selected~) => {
      let is_focused = focused == Some(node.id)
      let start_row = rows_out.length()
      for i in 0..<items.length() {
        if rows_out.length() >= max_rows {
          break
        }
        let is_sel = selected == i
        let row_st = node_style(node, pal, base_style, is_focused && is_sel)
        let mark = if is_sel { "> " } else { "  " }
        rows_out.push(
          @strip.Strip::of(mark + items[i], row_st).pad_to(cols, row_st),
        )
      }
      let row_h = rows_out.length() - start_row
      if row_h > 0 && node.focusable {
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
        boxes_out.push({
          id: node.id,
          bounds: rect,
          focusable: true,
          disabled: node.disabled,
        })
      }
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
    cells=cell_grid,
  )
  (frame, boxes_out)
}
