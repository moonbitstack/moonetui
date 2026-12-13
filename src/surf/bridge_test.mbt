// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "colour round-trips between moonetui and moonrgba" {
  assert_eq(@surf.colour_to_rgba(@style.Colour::Default) is None, true)
  let c = @style.Colour::rgb(0x12, 0x34, 0x56)
  match @surf.colour_to_rgba(c) {
    Some(rgba) => assert_eq(@surf.rgba_to_colour(rgba), c)
    None => fail("expected rgba color")
  }
}

///|
test "strips_to_cell_grid preserves wide glyphs and continuation cells" {
  let row = @strip.Strip::of(
    "中a",
    @style.Style::new(fg=@style.cyan, bold=true),
  )
  let grid = @surf.strips_to_cell_grid([row], 4)
  assert_eq(grid.cols, 4)
  assert_eq(grid.rows, 1)
  match grid.get(0, 0) {
    Some(c) => {
      assert_eq(c.glyph, "中")
      assert_eq(c.width, 2)
      assert_eq(c.style.bold, true)
    }
    None => fail("missing cell (0, 0)")
  }
  match grid.get(1, 0) {
    Some(c) => {
      assert_eq(c.glyph, "")
      assert_eq(c.width, 0)
    }
    None => fail("missing continuation cell (1, 0)")
  }
  match grid.get(2, 0) {
    Some(c) => {
      assert_eq(c.glyph, "a")
      assert_eq(c.width, 1)
    }
    None => fail("missing cell (2, 0)")
  }
}

///|
test "vt_to_cell_grid and strips_to_frame populate moonsurf frames" {
  let vt = @vt.Grid::new(4, 2)
  vt.write("hi")
  let cg = @surf.vt_to_cell_grid(vt)
  assert_eq(cg.get(0, 0).unwrap().glyph, "h")
  assert_eq(cg.get(1, 0).unwrap().glyph, "i")
  let frame = @surf.strips_to_frame(
    [@strip.Strip::of("ok", @style.default)],
    4,
    title="demo",
    dark=false,
  )
  assert_eq(frame.viewport.theme, @spec.ThemeMode::Light)
  assert_eq(frame.title, Some("demo"))
  assert_eq(frame.cells is Some(_), true)
}

///|
test "from_moonsurf_event translates key, pointer, wheel, resize, focus, paste" {
  let shift_tab = @surf.from_moonsurf_event(
    @spec.Event::KeyDown(
      key=@spec.Key::Tab,
      mods=@spec.Modifiers::new(shift=true),
      repeat=false,
    ),
  )
  assert_eq(
    shift_tab,
    Some(
      @event.Event::Key(
        @event.Key::with_mods(@event.KeyCode::BackTab, {
          ctrl: false,
          alt: false,
          shift: true,
        }),
      ),
    ),
  )
  let click = @surf.from_moonsurf_event(
    @spec.Event::Pointer(
      kind=@spec.PointerKind::Down,
      x=24.0,
      y=32.0,
      button=Some(@spec.PointerButton::Secondary),
      mods=@spec.Modifiers::none(),
    ),
  )
  assert_eq(
    click,
    Some(
      @event.Event::Mouse({
        kind: @event.MouseKind::Down,
        button: 2,
        x: 3,
        y: 2,
        mods: @event.none,
      }),
    ),
  )
  let scroll = @surf.from_moonsurf_event(
    @spec.Event::Wheel(
      dx=0.0,
      dy=-1.0,
      x=8.0,
      y=16.0,
      mods=@spec.Modifiers::none(),
    ),
  )
  assert_eq(
    scroll,
    Some(
      @event.Event::Mouse({
        kind: @event.MouseKind::ScrollUp,
        button: 0,
        x: 1,
        y: 1,
        mods: @event.none,
      }),
    ),
  )
  assert_eq(
    @surf.from_moonsurf_event(
      @spec.Event::Resize(@spec.Viewport::new(640.0, 320.0, cols=80, rows=20)),
    ),
    Some(@event.Event::Resize(80, 20)),
  )
  assert_eq(
    @surf.from_moonsurf_event(@spec.Event::Focus(true)),
    Some(@event.Event::FocusIn),
  )
  assert_eq(
    @surf.from_moonsurf_event(@spec.Event::Paste("abc")),
    Some(@event.Event::Paste("abc")),
  )
}

///|
test "EtuiEngine drives moonsurf ui Runtime with click, focus, and scheduled theme" {
  let runtime = @ui.Runtime::new(
    0,
    fn(model, msg : Int32) { model + msg },
    fn(model) {
      @ui.col("root", [
        @ui.heading("title", "Count: \{model}"),
        @ui.button("inc", "Increment").on_click_msg(1),
      ])
    },
    engine=@surf.EtuiEngine::new(),
    theme=@ui.Theme::default(
      mode=@spec.ThemeMode::Scheduled(light_hour=7, dark_hour=19),
    ),
  )
  runtime.set_clock_hour(22)
  let vp = @spec.Viewport::new(320.0, 64.0, cols=40, rows=4)
  let frame1 = @spec.App::step(runtime, @spec.RawInput::new(vp))
  assert_eq(frame1.cells is Some(_), true)
  let frame2 = @spec.App::step(
    runtime,
    @spec.RawInput::new(vp, events=[
      @spec.Event::Pointer(
        kind=@spec.PointerKind::Down,
        x=16.0,
        y=20.0,
        button=Some(@spec.PointerButton::Primary),
        mods=@spec.Modifiers::none(),
      ),
    ]),
  )
  assert_eq(runtime.model(), 1)
  assert_eq(frame2.cells.unwrap().get(0, 0).unwrap().glyph, "C")
}

///|
test "EtuiEngine lays out Row horizontally, gates Modal, and has zero diff on unchanged 200 frames" {
  let rt = @ui.Runtime::new(
    0,
    fn(model, msg : Int32) { model + msg },
    fn(model) {
      @ui.col("root", [
        @ui.row("bar", [
          @ui.button("left", "A").on_click_msg(1),
          @ui.button("right", "B").on_click_msg(10),
        ]),
        @ui.modal("dlg", "Hidden", open=model >= 10, children=[
          @ui.text("msg", "Open"),
        ]),
      ])
    },
    engine=@surf.EtuiEngine::new(),
  )
  let vp = @spec.Viewport::new(320.0, 64.0, cols=40, rows=4)
  let base_frame = @spec.App::step(rt, @spec.RawInput::new(vp))
  // First button "  [A]" is 5 cells (40px), gap 1 cell (8px), second button "  [B]" starts at x=48px.
  let clicked = @spec.App::step(
    rt,
    @spec.RawInput::new(vp, events=[
      @spec.Event::Pointer(
        kind=@spec.PointerKind::Down,
        x=56.0,
        y=8.0,
        button=Some(@spec.PointerButton::Primary),
        mods=@spec.Modifiers::none(),
      ),
    ]),
  )
  assert_eq(rt.model(), 10)
  assert_eq(
    clicked.cells.unwrap().diff(base_frame.cells.unwrap()).length() > 0,
    true,
  )
  let prev = clicked.cells.unwrap()
  for _ in 0..<200 {
    let f = @spec.App::step(rt, @spec.RawInput::new(vp))
    assert_eq(prev.diff(f.cells.unwrap()).length(), 0)
  }
}

///|
priv struct TestCellWidget {
  glyph : String
}

///|
impl @ui.Widget for TestCellWidget with fn widget_name(_self) {
  "test-cell-widget"
}

///|
impl @ui.Widget for TestCellWidget with fn measure(_self, _avail) {
  (80.0, 16.0)
}

///|
impl @ui.Widget for TestCellWidget with fn draw_pixel(
  _self,
  _rect,
  _pal,
  _focused,
  _hovered,
) {
  []
}

///|
impl @ui.Widget for TestCellWidget with fn draw_cells(
  self,
  grid,
  x,
  y,
  _w,
  _h,
  pal,
  _focused,
  _hovered,
) {
  grid.put_str(
    x,
    y,
    self.glyph,
    style=@spec.CellStyle::new(fg=Some(pal.accent)),
  )
}

///|
impl @ui.Widget for TestCellWidget with fn semantic(
  self,
  id,
  rect,
  focused,
  _hovered,
) {
  @spec.SemanticNode::new(
    id.value(),
    @spec.Role::Custom("test-cell-widget"),
    rect,
    label=self.glyph,
    focused~,
  )
}

///|
test "EtuiEngine renders Custom(&Widget) into CellGrid and semantic" {
  let rt = @ui.Runtime::new(
    0,
    fn(model, _msg : Int32) { model },
    fn(_model) {
      @ui.custom("cw", TestCellWidget::{ glyph: "OK", }, focusable=true)
    },
    engine=@surf.EtuiEngine::new(),
  )
  let vp = @spec.Viewport::new(320.0, 64.0, cols=40, rows=4)
  let frame = @spec.App::step(rt, @spec.RawInput::new(vp))
  let grid = frame.cells.unwrap()
  assert_eq(grid.get(0, 0).unwrap().glyph, "O")
  assert_eq(grid.get(1, 0).unwrap().glyph, "K")
  assert_eq(frame.semantic.length(), 1)
  assert_eq(frame.semantic[0].label, "OK")
  assert_eq(frame.semantic[0].role, @spec.Role::Custom("test-cell-widget"))
}

///|
test "from_moonsurf_event maps Touch and ImeCommit" {
  assert_eq(
    @surf.from_moonsurf_event(
      @spec.Event::Touch(
        id=0,
        kind=@spec.PointerKind::Down,
        x=16.0,
        y=32.0,
        pressure=1.0,
        mods=@spec.Modifiers::none(),
      ),
    ),
    Some(
      @event.Event::Mouse({
        kind: @event.MouseKind::Down,
        button: 0,
        x: 2,
        y: 2,
        mods: @event.none,
      }),
    ),
  )
  assert_eq(
    @surf.from_moonsurf_event(@spec.Event::ImeCommit("中文")),
    Some(@event.Event::Paste("中文")),
  )
  assert_eq(
    @surf.from_moonsurf_event(
      @spec.Event::ImePreedit(text="zh", cursor_start=0, cursor_end=2),
    ),
    None,
  )
  assert_eq(
    @surf.from_moonsurf_event(
      @spec.Event::FileDrop(paths=["x.txt"], x=0.0, y=0.0),
    ),
    None,
  )
}
