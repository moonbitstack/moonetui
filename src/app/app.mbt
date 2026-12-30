// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
pub struct App[D] {
  driver : D
  plain : Bool
  quit : Array[@event.Key]
  mut root : Node
  parser : @input.Parser
  mut base : @style.Style
  mut sheet : @design.Stylesheet
  frame_ms : Int32
  mut rects : Map[Int32, @geom.Region]
  mut bare : Map[Int32, @geom.Region]
  mut views : Map[Int32, View]
  mut styled : Map[Int32, @design.Resolved]
  inbox : Array[@widget.Out]
  handlers : Array[(@widget.Out) -> Bool]
  timers : Array[Timer]
  screens : Array[Screen]
  mut anims : Map[Int32, Anim]
  mut prev_bare : Map[Int32, @geom.Region]
  /// Where the last frame put each node, to find what a relayout moved.
  mut prev_rects : Map[Int32, @geom.Region]
  mut size : @geom.Size
  mut focus : Int32
  mut hover : Int32
  off : Array[Int32]
  mut prev : Array[@strip.Strip]
  /// The placements of the last frame, kept so a frame that redraws part of
  /// the screen can compose those rows without placing the tree again.
  mut scene : @comp.Scene
  /// Rows to compose again before the next frame is written.
  damage : Array[Int32]
  /// The next frame is drawn whole, whatever the damage says.
  mut wiped : Bool
  /// The tree has to be placed again before the next frame.
  mut layout : Bool
  mut dirty : Bool
  mut running : Bool
  mut last_frame : Int32
  mut pending_resize : @geom.Size?
  mut resize_at : Int32
  mut measured : @geom.Size
  mut ticked : Int32
  /// Where the terminal's cursor was left, row and column, and how it looked.
  mut caret : (Int32, Int32, @widget.Caret)?
  /// A caret was shown, so the user's own shape is put back on the way out.
  mut caret_shown : Bool
}

///|
const RESIZE_SETTLE_MS : Int32 = 8

///|
pub fn[D] App::new(
  driver : D,
  root : Node,
  base~ : @style.Style = @style.default,
  sheet~ : @design.Stylesheet = @design.Stylesheet::new(),
  fps~ : Int32 = 60,
  plain~ : Bool = false,
  quit~ : Array[@event.Key] = [ctrl_c],
) -> App[D] {
  {
    driver,
    plain,
    quit,
    root,
    parser: @input.Parser::new(),
    base,
    sheet,
    frame_ms: if fps > 0 {
      1000 / fps
    } else {
      16
    },
    rects: Map([]),
    bare: Map([]),
    views: Map([]),
    styled: Map([]),
    inbox: [],
    handlers: [],
    timers: [],
    screens: [],
    anims: Map([]),
    prev_bare: Map([]),
    prev_rects: Map([]),
    size: @geom.Size::new(80, 24),
    focus: -1,
    hover: -1,
    off: [],
    prev: [],
    scene: @comp.Scene::new(@geom.Size::new(80, 24)),
    damage: [],
    wiped: true,
    layout: true,
    dirty: true,
    running: false,
    last_frame: 0,
    pending_resize: None,
    resize_at: 0,
    measured: @geom.Size::new(80, 24),
    ticked: 0,
    caret: None,
    caret_shown: false,
  }
}

///|
pub fn[D : @driver.Driver] App::start(self : App[D]) -> Unit raise {
  self.driver.start()
  if !self.plain {
    self.driver.write(@driver.enter())
  }
  self.size = self.driver.size()
  self.measured = self.size
  self.running = true
  self.dirty = true
  self.prev = []
  self.focus_next(1)
  self.wipe()
  self.render()
  self.last_frame = self.driver.now()
  self.ticked = self.last_frame
}

///|
pub fn[D : @driver.Driver] App::stop(self : App[D]) -> Unit raise {
  self.running = false
  if !self.plain {
    if self.caret_shown {
      self.driver.write(@widget.caret.sequence())
    }
    self.driver.write(@driver.leave())
  }
  self.driver.flush()
  self.driver.stop()
}

///|
pub fn[D : @driver.Driver] App::step(self : App[D]) -> Bool raise {
  if !self.running {
    return false
  }
  let chunk = self.driver.poll(self.frame_ms)
  let events : Array[@event.Event] = []
  if chunk.length() > 0 {
    self.parser.feed(chunk, events)
  } else {
    self.parser.idle(events)
  }
  for ev in events {
    self.dispatch(ev)
  }
  let now = self.driver.now()
  self.fire_timers(now)
  let since = now - self.ticked
  if since >= self.frame_ms || since < 0 {
    self.ticked = now
    let ms = if since < 0 { self.frame_ms } else { since }
    self.root.each_leaf((id, widget) => {
      ignore(self.deliver_to(id, widget, Tick(ms)))
    })
  }
  // Few terminals report a resize in-band, so the size is measured as well.
  let measured = self.driver.size()
  if measured != self.measured {
    self.measured = measured
    self.pending_resize = Some(measured)
    self.resize_at = now
  }
  match self.pending_resize {
    Some(size) =>
      if now - self.resize_at >= RESIZE_SETTLE_MS {
        self.size = size
        self.pending_resize = None
        self.prev = []
        self.wipe()
      }
    None => ()
  }
  // What input changed is drawn in the same step; the frame interval paces only what timers
  // and ticks change, so a key press never waits for the next frame.
  let since = now - self.last_frame
  if self.dirty && (events.length() > 0 || since < 0 || since >= self.frame_ms) {
    self.render()
    self.last_frame = now
  }
  self.running
}

///|
pub fn[D : @driver.Driver] App::run(self : App[D]) -> Unit raise {
  self.start()
  while self.step() {

  }
  self.stop()
}

///|
fn[D] App::quits(self : App[D], key : @event.Key) -> Bool {
  for quit in self.quit {
    if quit == key {
      return true
    }
  }
  false
}

///|
pub fn[D] App::quit(self : App[D]) -> Unit {
  self.running = false
}

///|
pub fn[D] App::drain(self : App[D]) -> Array[@widget.Out] {
  let out : Array[@widget.Out] = []
  for item in self.inbox {
    out.push(item)
  }
  self.inbox.clear()
  out
}

///|
pub fn[D] App::focused(self : App[D]) -> Int32 {
  self.focus
}

///|
pub fn[D] App::hovering(self : App[D]) -> Int32 {
  self.hover
}

///|
/// A disabled node takes no input, holds no focus, and can be restyled by the
/// `:disabled` pseudo-class.
pub fn[D] App::disable(self : App[D], id : Int32) -> Unit {
  if !self.off.contains(id) {
    self.off.push(id)
    if self.focus == id {
      self.focus_next(1)
    }
    self.wipe()
  }
}

///|
pub fn[D] App::enable(self : App[D], id : Int32) -> Unit {
  let kept : Array[Int32] = []
  for own in self.off {
    if own != id {
      kept.push(own)
    }
  }
  if kept.length() != self.off.length() {
    self.off.clear()
    for own in kept {
      self.off.push(own)
    }
    self.wipe()
  }
}

///|
pub fn[D] App::is_disabled(self : App[D], id : Int32) -> Bool {
  self.off.contains(id)
}

///|
/// The app's message hook: every message a widget emits, and every focus
/// or scroll move the app itself reports, passes here first. A
/// handler that answers true claims the message and the built-in behaviour
/// never runs.
pub fn[D] App::on(self : App[D], handler : (@widget.Out) -> Bool) -> Unit {
  self.handlers.push(handler)
}
