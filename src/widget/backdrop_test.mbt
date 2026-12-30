// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "Backdrop dims background, traps Tab/wheel, and dismisses on Esc" {
  let bg : Array[@strip.Strip] = [
    @strip.Strip::of(
      "background row 0",
      @style.Style::new(fg=@style.Colour::rgb(200, 200, 200)),
    ),
    @strip.Strip::of(
      "background row 1",
      @style.Style::new(fg=@style.Colour::rgb(200, 200, 200)),
    ),
    @strip.Strip::of(
      "background row 2",
      @style.Style::new(fg=@style.Colour::rgb(200, 200, 200)),
    ),
  ]
  let dlg = @widget.Static::new("OK")
  let modal = @widget.Backdrop::new(
    dlg,
    @geom.Size::new(6, 1),
    background=bg,
    dim_factor=50,
  )
  let r0 = modal.render_line(0, @geom.Size::new(20, 3))
  assert_eq(r0.cell_length(), 20)
  assert_true(r0.segs[0].style.attrs.dim)
  let ctx = @widget.Ctx::new(9, @geom.Size::new(20, 3), focused=true)
  // Wheel and Tab are swallowed while open.
  assert_true(
    modal.handle(
      ctx,
      @widget.Mouse({
        kind: @event.MouseKind::ScrollDown,
        button: 0,
        x: 0,
        y: 0,
        mods: @event.none,
      }),
    ),
  )
  assert_true(modal.is_open())
  assert_true(
    modal.handle(ctx, @widget.Key({ code: @event.Tab, mods: @event.none, })),
  )
  assert_true(modal.is_open())
  // Esc closes and emits Dismissed.
  assert_true(
    modal.handle(ctx, @widget.Key({ code: @event.Escape, mods: @event.none, })),
  )
  assert_eq(modal.is_open(), false)
  assert_eq(ctx.asked().contains(@widget.Dismissed(id=9)), true)
}
