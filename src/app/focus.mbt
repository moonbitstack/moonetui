// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn[D] App::give_focus(self : App[D], id : Int32) -> Unit {
  if id == self.focus || self.off.contains(id) {
    return
  }
  let old = self.focus
  self.focus = id
  if old >= 0 {
    self.deliver(old, Focus(false)) |> ignore
    self.inbox.push(Blurred(id=old))
  }
  self.deliver(id, Focus(true)) |> ignore
  self.inbox.push(Focused(id~))
  self.ensure_visible(id)
  if old >= 0 {
    self.touch(old)
  }
  self.touch(id)
}

///|
fn[D] App::at(self : App[D], x : Int32, y : Int32) -> (Int32, @geom.Region)? {
  let mut found : (Int32, @geom.Region)? = None
  for id, rect in self.rects {
    if rect.contains(x, y) {
      match found {
        Some((_, best)) =>
          if rect.area() < best.area() {
            found = Some((id, rect))
          }
        None => found = Some((id, rect))
      }
    }
  }
  match found {
    Some((id, rect)) =>
      match self.root.find(id) {
        Some(_) => Some((id, rect))
        None => None
      }
    None => None
  }
}

///|
fn[D] App::fire_timers(self : App[D], now : Int32) -> Unit {
  if self.timers.length() == 0 {
    return
  }
  let keep : Array[Timer] = []
  for timer in self.timers {
    if now >= timer.at {
      let fire = timer.fire
      fire()
      if timer.repeat {
        keep.push({ ..timer, at: timer.at + timer.ms, })
      }
    } else {
      keep.push(timer)
    }
  }
  self.timers.clear()
  for timer in keep {
    self.timers.push(timer)
  }
}

///|
/// The rules and states that styles are resolved against right now.
fn[D] App::theme(self : App[D]) -> Theme {
  Theme::new(
    sheet=self.sheet,
    focus=self.focus,
    hover=self.hover,
    disabled=self.off,
    base=self.base,
  )
}

///|
/// Start, retarget, finish or drop the glides. A node joins when it carries a
/// transition and its place moved since the last frame; one already moving
/// picks the new target up from wherever it shows right now.
fn[D] App::update_anims(
  self : App[D],
  targets : Map[Int32, @geom.Region],
  now : Int32,
) -> Unit {
  let live : Map[Int32, Anim] = Map([])
  for id, rect in targets {
    let res = match self.styled.get(id) {
      Some(res) => res
      None => continue
    }
    if res.transition <= 0 {
      match self.anims.get(id) {
        Some(running) =>
          if now - running.start < running.ms {
            live[id] = running
          }
        None => ()
      }
      continue
    }
    match self.anims.get(id) {
      Some(running) => {
        if now - running.start >= running.ms &&
          running.to.x == rect.x &&
          running.to.y == rect.y {
          continue
        }
        if running.to.x == rect.x &&
          running.to.y == rect.y &&
          running.ms == res.transition {
          live[id] = running
        } else {
          live[id] = {
            from: running.at(now),
            to: rect,
            start: now,
            ms: res.transition,
          }
        }
      }
      None =>
        match self.prev_bare.get(id) {
          Some(prev) =>
            if prev.x != rect.x || prev.y != rect.y {
              live[id] = {
                from: prev,
                to: rect,
                start: now,
                ms: res.transition,
              }
            }
          None => ()
        }
    }
  }
  self.anims = live
}

///|
/// The quit key most terminal programs answer to. An application whose text
/// fields want it for copying passes another list, or `[]` and quits itself.
pub let ctrl_c : @event.Key = {
  code: Char(99),
  mods: { ctrl: true, alt: false, shift: false, },
}

///|
/// Escape, which readers expect to leave a screen, and which is handed to the
/// widget under the keyboard first: a dialog closes before the program does.
pub let esc : @event.Key = @event.Key::of(Escape)

///|
/// `q`, the other key readers try when they want out.
pub let q : @event.Key = @event.Key::of(Char(113))

///|
fn[D] App::scroll_key(self : App[D], key : @event.Key) -> Bool {
  let found = self.root.scroll_around(self.focus)
  let (host, state) = match found {
    None => return false
    Some(pair) => pair
  }
  ignore(host)
  let moved = match key.code {
    Up => state.scroll_by(dy=-1)
    Down => state.scroll_by(dy=1)
    PageUp => state.scroll_by(dy=-state.vh)
    PageDown => state.scroll_by(dy=state.vh)
    Left => state.scroll_by(dx=-1)
    Right => state.scroll_by(dx=1)
    Home => state.scroll_to(y=0)
    End => state.scroll_to(y=state.max_y())
    _ => false
  }
  if moved {
    self.touch(host)
    self.inbox.push(Scrolled(id=host, x=state.x, y=state.y))
  }
  moved
}

///|
const WHEEL_STEP : Int32 = 3

///|
fn[D] App::wheel(self : App[D], mouse : @event.Mouse) -> Unit {
  let mut handled = false
  match self.at(mouse.x, mouse.y) {
    Some((id, rect)) => {
      let inside = { ..mouse, x: mouse.x - rect.x, y: mouse.y - rect.y, }
      handled = self.deliver(id, Mouse(inside))
    }
    None => ()
  }
  if handled {
    return
  }
  let (dx, dy) = match mouse.kind {
    ScrollUp => (0, -WHEEL_STEP)
    ScrollDown => (0, WHEEL_STEP)
    ScrollLeft => (-WHEEL_STEP, 0)
    _ => (WHEEL_STEP, 0)
  }
  let mut host = -1
  let mut smallest = 0
  for id, _ in self.views {
    if self.off.contains(id) {
      continue
    }
    let rect = self.rect_of(id)
    if !rect.contains(mouse.x, mouse.y) {
      continue
    }
    if host < 0 || rect.area() < smallest {
      host = id
      smallest = rect.area()
    }
  }
  if host < 0 {
    return
  }
  match self.views.get(host) {
    Some(view) =>
      if view.state.scroll_by(dx~, dy~) {
        self.touch(host)
        self.inbox.push(Scrolled(id=host, x=view.state.x, y=view.state.y))
      }
    None => ()
  }
}

///|
/// Keep the node that just took focus inside every scroll container that
/// holds it, innermost first. The regions come from the last render, so this
/// runs only once a frame exists.
fn[D] App::ensure_visible(self : App[D], id : Int32) -> Unit {
  let mut target = id
  let mut depth = 0
  while depth < 8 {
    depth = depth + 1
    let found = self.root.scroll_around(target)
    let (host, state) = match found {
      None => return
      Some(pair) => pair
    }
    let rect = match self.bare.get(target) {
      None => return
      Some(rect) => rect
    }
    let host_area = match self.bare.get(host) {
      None => return
      Some(area) => area
    }
    let res = match self.styled.get(host) {
      None => return
      Some(res) => res
    }
    let content = res.content_region(host_area)
    let top = rect.y - content.y + state.y
    let bottom = top + rect.height
    let left = rect.x - content.x + state.x
    let right = left + rect.width
    let mut moved = false
    if top < state.y {
      moved = state.scroll_to(y=top) || moved
    } else if bottom > state.y + state.vh {
      moved = state.scroll_to(y=bottom - state.vh) || moved
    }
    if left < state.x {
      moved = state.scroll_to(x=left) || moved
    } else if right > state.x + state.vw {
      moved = state.scroll_to(x=right - state.vw) || moved
    }
    if moved {
      self.touch(host)
    }
    target = host
  }
}
