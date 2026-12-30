// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn outer_extent(res : @design.Resolved, dir : @layout.Dir) -> Int32 {
  let ring = match res.border {
    @design.Off => 0
    _ => 2
  }
  let pad = match dir {
    Vertical => res.padding.height()
    Horizontal => res.padding.width()
  }
  let margin = match dir {
    Vertical => res.margin.height()
    Horizontal => res.margin.width()
  }
  ring + pad + margin
}

///|
pub fn Node::place(
  self : Node,
  area : @geom.Region,
  clip : @geom.Region,
  scene : @comp.Scene,
  rects : Map[Int32, @geom.Region],
  styled~ : Map[Int32, @design.Resolved] = Map([]),
  theme~ : Theme = Theme::new(),
  inherited~ : @style.Style = @style.default,
  views~ : Map[Int32, View] = Map([]),
  bare~ : Map[Int32, @geom.Region] = Map([]),
  offsets~ : Map[Int32, @geom.Offset] = Map([]),
) -> Unit {
  let res = self.resolve(theme, inherited)
  if res.hidden {
    return
  }
  let framed = res.margin.shrink_region(area)
  // A style offset, and any an animation is still working off, move the
  // node without telling the layout: siblings keep the space it left.
  let slide : @geom.Offset = { x: res.offset_x, y: res.offset_y, }
  let framed = match offsets.get(self.id()) {
    Some(extra) =>
      framed.translate({ x: slide.x + extra.x, y: slide.y + extra.y, })
    None =>
      if slide.x != 0 || slide.y != 0 {
        framed.translate(slide)
      } else {
        framed
      }
  }
  let visible = framed.intersection(clip)
  rects[self.id()] = visible
  bare[self.id()] = framed
  match self {
    Leaf(id~, ..) => {
      scene.place(id, framed, clip)
      styled[id] = res
    }
    Stack(id~, dir~, gap~, kids~, ..) => {
      let content = res.content_region(framed)
      let flow : Array[(Node, @design.Resolved)] = []
      let docked : Array[(Node, @design.Resolved)] = []
      let anchored : Array[(Node, @design.Resolved)] = []
      for kid in kids {
        let kid_res = kid.resolve(theme, res.text)
        if kid_res.hidden {
          continue
        }
        match kid_res.dock {
          Some(_) => docked.push((kid, kid_res))
          None =>
            match kid_res.anchor {
              // An anchored box is laid out against the parent's edges, not
              // along the flow, so it takes none of the flow's space.
              Some(_) => anchored.push((kid, kid_res))
              None => flow.push((kid, kid_res))
            }
        }
      }
      // Same-edge docks overlap and only the tallest takes space. Docks go first and
      // in reverse, since the first placement on a column wins it.
      let mut edge_top = 0
      let mut edge_right = 0
      let mut edge_bottom = 0
      let mut edge_left = 0
      let mut i = docked.length() - 1
      while i >= 0 {
        let (kid, kid_res) = docked[i]
        let want_v = kid.hint(content.size(), Vertical, theme~)
        let want_h = kid.hint(content.size(), Horizontal, theme~)
        let rect = match kid_res.dock {
          Some(Top) => {
            if want_v > edge_top {
              edge_top = want_v
            }
            @geom.Region::new(content.x, content.y, content.width, want_v)
          }
          Some(Bottom) => {
            if want_v > edge_bottom {
              edge_bottom = want_v
            }
            @geom.Region::new(
              content.x,
              content.y + at_least_zero(content.height - want_v),
              content.width,
              want_v,
            )
          }
          Some(Left) => {
            if want_h > edge_left {
              edge_left = want_h
            }
            @geom.Region::new(content.x, content.y, want_h, content.height)
          }
          Some(Right) => {
            if want_h > edge_right {
              edge_right = want_h
            }
            @geom.Region::new(
              content.x + at_least_zero(content.width - want_h),
              content.y,
              want_h,
              content.height,
            )
          }
          None => content
        }
        kid.place(
          rect,
          visible,
          scene,
          rects,
          styled~,
          theme~,
          inherited=res.text,
          views~,
          bare~,
          offsets~,
        )
        i = i - 1
      }
      // Docks claim their edge of the column first; anchors then take their
      // place against what is left, over whatever the flow puts there.
      for pair in anchored {
        let (kid, kid_res) = pair
        let anchor = match kid_res.anchor {
          Some(own) => own
          None => continue
        }
        let want = @geom.Size::new(
          anchored_extent(kid, kid_res, Horizontal, content.size(), theme),
          anchored_extent(kid, kid_res, Vertical, content.size(), theme),
        )
        kid.place(
          @layout.anchor_region(content, want, anchor~, pivot=kid_res.pivot),
          visible,
          scene,
          rects,
          styled~,
          theme~,
          inherited=res.text,
          views~,
          bare~,
          offsets~,
        )
      }
      let inner = @geom.Region::new(
        content.x + edge_left,
        content.y + edge_top,
        at_least_zero(content.width - edge_left - edge_right),
        at_least_zero(content.height - edge_top - edge_bottom),
      )
      let boxes : Array[@layout.Box] = []
      let wants : Array[Int32] = []
      for pair in flow {
        boxes.push(pair.1.box(dir, pair.0.box()))
        wants.push(pair.0.hint(inner.size(), dir, theme~))
      }
      let slots = @layout.arrange(inner, dir, boxes, wants, gap~)
      let mut used = 0
      for slot in slots {
        used = used + @layout.main_of(slot.size(), dir)
      }
      used = used + gap * at_least_zero(flow.length() - 1)
      let slack = @layout.main_of(inner.size(), dir) - used
      let shift : @geom.Offset = match dir {
        Vertical => { x: 0, y: res.align.main_offset(dir, slack), }
        Horizontal => { x: res.align.main_offset(dir, slack), y: 0, }
      }
      for i in 0..<flow.length() {
        let (kid, _) = flow[i]
        kid.place(
          slots[i].translate(shift),
          visible,
          scene,
          rects,
          styled~,
          theme~,
          inherited=res.text,
          views~,
          bare~,
          offsets~,
        )
      }
      // After the children, so the chrome lands behind them.
      if res.has_chrome() {
        scene.place(id, framed, clip)
        styled[id] = res
      }
    }
    Grid(id~, cols~, rows~, gutter~, kids~, ..) => {
      let content = res.content_region(framed)
      let shown : Array[(Node, @design.Resolved)] = []
      for kid in kids {
        let kid_res = kid.resolve(theme, res.text)
        if !kid_res.hidden {
          shown.push((kid, kid_res))
        }
      }
      let gkids : Array[@layout.GridChild] = []
      for pair in shown {
        gkids.push(
          @layout.GridChild::new(
            col_span=span_of(pair.1.column_span),
            row_span=span_of(pair.1.row_span),
            height=pair.0.hint(content.size(), Vertical, theme~),
          ),
        )
      }
      let slots = @layout.grid_slots(gkids, cols~, rows~)
      let cells = @layout.arrange_grid(content, slots, gkids, cols~, gutter~)
      for i in 0..<shown.length() {
        let (kid, _) = shown[i]
        kid.place(
          cells[i],
          visible,
          scene,
          rects,
          styled~,
          theme~,
          inherited=res.text,
          views~,
          bare~,
          offsets~,
        )
      }
      // After the children, so the chrome lands behind them.
      if res.has_chrome() {
        scene.place(id, framed, clip)
        styled[id] = res
      }
    }
    Scroll(id~, kid~, state~, bar~, ..) => {
      let content = res.content_region(framed)
      let want_h = kid.hint(content.size(), Vertical, theme~)
      let want_w = kid.hint(content.size(), Horizontal, theme~)
      let vbar = content.height > 0 && want_h > content.height
      let hbar = content.width > 0 && want_w > content.width
      let vw = if vbar {
        at_least_zero(content.width - 1)
      } else {
        content.width
      }
      let vh = if hbar {
        at_least_zero(content.height - 1)
      } else {
        content.height
      }
      state.vw = vw
      state.vh = vh
      state.cw = if want_w > vw { want_w } else { vw }
      state.ch = if want_h > vh { want_h } else { vh }
      state.scroll_to() |> ignore
      let inner = @geom.Region::new(content.x, content.y, vw, vh)
      let child = @geom.Region::new(
        content.x - state.x,
        content.y - state.y,
        state.cw,
        state.ch,
      )
      kid.place(
        child,
        inner.intersection(visible),
        scene,
        rects,
        styled~,
        theme~,
        inherited=res.text,
        views~,
        bare~,
        offsets~,
      )
      let bar_style = res.scrollbar.unwrap_or(bar)
      views[id] = { state, bar: bar_style, vbar, hbar, }
      styled[id] = res
      if res.has_chrome() || vbar || hbar {
        scene.place(id, framed, clip)
      }
    }
  }
}
