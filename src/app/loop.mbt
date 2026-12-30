// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Put a message in the stream the app drains from, as if a widget had sent
/// it.
pub fn[D] App::post(self : App[D], out : @widget.Out) -> Unit {
  self.inbox.push(out)
}

///|
/// Run `fire` every `ms` milliseconds of the driver's clock, until the app
/// stops.
pub fn[D : @driver.Driver] App::every(
  self : App[D],
  ms : Int32,
  fire : () -> Unit,
) -> Unit {
  if ms <= 0 {
    return
  }
  self.timers.push({ ms, at: self.driver.now() + ms, repeat: true, fire, })
}

///|
pub fn[D : @driver.Driver] App::after(
  self : App[D],
  ms : Int32,
  fire : () -> Unit,
) -> Unit {
  if ms <= 0 {
    return
  }
  self.timers.push({ ms, at: self.driver.now() + ms, repeat: false, fire, })
}

///|
/// Restyle the whole tree with another stylesheet, as a theme switch does.
pub fn[D] App::set_sheet(self : App[D], sheet : @design.Stylesheet) -> Unit {
  self.sheet = sheet
  self.wipe()
}

///|
/// Restyle the whole tree with another theme: the colours it inherits, and
/// the rules every role names. One call is a theme switch.
pub fn[D] App::set_theme(self : App[D], theme : @design.Theme) -> Unit {
  self.base = theme.base()
  self.sheet = theme.sheet()
  self.wipe()
}

///|
/// Swap the tree the app is showing, keeping the focus where it was. The
/// frame loop redraws on the next step.
pub fn[D] App::swap_root(self : App[D], root : Node) -> Unit {
  self.root = root
  self.wipe()
}

///|
/// Cover the screen with a new tree: the one showing, and where its focus
/// sits, is pushed down and comes back when popped.
pub fn[D] App::push_screen(self : App[D], root : Node) -> Unit {
  self.screens.push({ root: self.root, focus: self.focus, })
  self.root = root
  self.focus = -1
  self.prev = []
  self.prev_bare = Map([])
  self.anims = Map([])
  self.focus_next(1)
  self.wipe()
}

///|
pub fn[D] App::pop_screen(self : App[D]) -> Unit {
  match self.screens.pop() {
    Some(screen) => {
      self.root = screen.root
      self.focus = -1
      self.prev = []
      self.prev_bare = Map([])
      self.anims = Map([])
      self.give_focus(screen.focus)
      self.wipe()
    }
    None => ()
  }
}

///|
pub fn[D] App::screen_depth(self : App[D]) -> Int32 {
  self.screens.length() + 1
}

///|
pub fn[D] App::focus_next(self : App[D], step : Int32) -> Unit {
  let ring = self.root.focus_ring(theme=self.theme())
  let open : Array[Int32] = []
  for id in ring {
    if !self.off.contains(id) {
      open.push(id)
    }
  }
  if open.length() == 0 {
    return
  }
  let mut at = -1
  for i in 0..<open.length() {
    if open[i] == self.focus {
      at = i
    }
  }
  let count = open.length()
  let next = if at < 0 {
    if step > 0 {
      0
    } else {
      count - 1
    }
  } else {
    ((at + step) % count + count) % count
  }
  self.give_focus(open[next])
}

///|
pub fn[D] App::rect_of(self : App[D], id : Int32) -> @geom.Region {
  match self.rects.get(id) {
    Some(rect) => rect
    None => @geom.Region::new(0, 0, 0, 0)
  }
}

///|
/// Where the node sits before clipping; scrolling clips a widget's window
/// without shrinking what it is asked to draw.
fn[D] App::bare_of(self : App[D], id : Int32) -> @geom.Region {
  match self.bare.get(id) {
    Some(rect) => rect
    None => self.rect_of(id)
  }
}

///|
pub fn[D] App::screen(self : App[D]) -> Array[String] {
  let out : Array[String] = []
  for row in self.prev {
    out.push(row.text())
  }
  out
}

///|
fn[D : @driver.Driver] App::dispatch(self : App[D], ev : @event.Event) -> Unit {
  match ev {
    Key(key) => {
      // ctrl-c leaves whether or not a widget would have taken it: a terminal
      // program with a key it cannot be interrupted by is a bug.
      if self.quits(key) && key == ctrl_c {
        self.running = false
        return
      }
      let handled = self.deliver(self.focus, Key(key))
      if !handled {
        // The other quit keys come after the widget, so escape can close a
        // dialog before it closes the application.
        if self.quits(key) {
          self.running = false
          return
        }
        match key.code {
          Tab => self.focus_next(1)
          BackTab => self.focus_next(-1)
          _ => self.scroll_key(key) |> ignore
        }
      }
    }
    Paste(text) => self.deliver(self.focus, Paste(text)) |> ignore
    Mouse(mouse) => {
      self.track_hover(mouse.x, mouse.y)
      match mouse.kind {
        ScrollUp | ScrollDown | ScrollLeft | ScrollRight => self.wheel(mouse)
        _ =>
          match self.at(mouse.x, mouse.y) {
            Some((id, rect)) => {
              let inside = {
                ..mouse,
                x: mouse.x - rect.x,
                y: mouse.y - rect.y,
              }
              self.deliver(id, Mouse(inside)) |> ignore
            }
            None => ()
          }
      }
    }
    Resize(width, height) => {
      self.pending_resize = Some(@geom.Size::new(width, height))
      self.resize_at = self.driver.now()
    }
    FocusIn => ()
    FocusOut => ()
  }
}

///|
/// The node the pointer rests on, smallest first so a child wins over the
/// container that holds it. A move restyles the tree, so it marks a frame.
fn[D] App::track_hover(self : App[D], x : Int32, y : Int32) -> Unit {
  let mut found = -1
  let mut smallest = 0
  for id, rect in self.rects {
    if rect.contains(x, y) {
      if found < 0 || rect.area() < smallest {
        found = id
        smallest = rect.area()
      }
    }
  }
  if found != self.hover {
    self.hover = found
    self.wipe()
  }
}

///|
fn[D] App::deliver(self : App[D], id : Int32, msg : @widget.Msg) -> Bool {
  if id < 0 || self.off.contains(id) {
    return false
  }
  match self.root.find(id) {
    None => false
    Some(widget) => self.deliver_to(id, widget, msg)
  }
}

///|
fn[D] App::deliver_to(
  self : App[D],
  id : Int32,
  widget : &@widget.Widget,
  msg : @widget.Msg,
) -> Bool {
  if self.off.contains(id) {
    return false
  }
  let rect = self.rect_of(id)
  let content = match self.styled.get(id) {
    Some(res) => res.content_region(rect).size()
    None => rect.size()
  }
  let ctx = @widget.Ctx::new(id, content, focused=id == self.focus)
  let handled = widget.handle(ctx, msg)
  for out in ctx.asked() {
    self.act(out)
  }
  handled
}

///|
fn[D] App::act(self : App[D], out : @widget.Out) -> Unit {
  for handler in self.handlers {
    if handler(out) {
      return
    }
  }
  match out {
    Repaint(id~) => self.repaint(id)
    TakeFocus(id~) => self.give_focus(id)
    Quit => self.running = false
    _ => self.inbox.push(out)
  }
}
