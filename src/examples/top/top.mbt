// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0
//
// Four regions on one page: cores on the left, memory and the network on the
// right, the busiest processes under them. The numbers are a fixed function of
// the tick, so the page is the same page twice and a frame test can read it.

///|
pub struct Monitor {
  mut tick : Int32
  mut held : Bool
  mut pick : Int32
  mut sort_by : Int32
}

///|
pub fn Monitor::new() -> Monitor {
  { tick: 0, held: false, pick: 0, sort_by: 0, }
}

///|
pub fn Monitor::step(self : Monitor) -> Unit {
  if !self.held {
    self.tick = self.tick + 1
  }
}

///|
pub fn Monitor::toggle(self : Monitor) -> Unit {
  self.held = !self.held
}

///|
pub fn Monitor::tick(self : Monitor) -> Int32 {
  self.tick
}

///|
/// A core's load: a wave with a slow drift, different for every core.
fn core_load(core : Int32, tick : Int32) -> Int32 {
  let phase = (tick + core * 7) % 40
  let wave = if phase < 20 { phase * 3 } else { (40 - phase) * 3 }
  let base = 20 + core * 6
  let value = base + wave / 2
  if value > 100 {
    100
  } else {
    value
  }
}

///|
fn memory(tick : Int32) -> Int32 {
  48 + tick % 9
}

///|
fn swap(tick : Int32) -> Int32 {
  12 + tick % 5
}

///|
/// One reading of the network, in kilobytes a second, 0 to 8 for the chart.
fn net(tick : Int32, offset : Int32) -> Int32 {
  // Two waves of different lengths added together: traffic swells and settles,
  // and a sawtooth reads as a glitch rather than as a chart. The result is a
  // level from 0 to 7, which is one glyph per column.
  let slow = triangle(tick + offset, 47)
  let fast = triangle(tick * 3 + offset, 23)
  (slow * 7 + fast * 3) / 26
}

///|
/// A wave from 0 to `period / 2` and back, for a positive or negative index.
fn triangle(at : Int32, period : Int32) -> Int32 {
  let half = period / 2
  let phase = (at % period + period) % period
  if phase < half {
    phase
  } else {
    period - phase
  }
}

///|
let label_style : @style.Style = @style.Style::new(fg=@theme.muted)

///|
let value_style : @style.Style = @style.Style::new(fg=@theme.ink, bold=true)

///|
let cpu_style : @style.Style = @style.Style::new(fg=@theme.accent)

///|
let mem_style : @style.Style = @style.Style::new(fg=@theme.good)

///|
let swp_style : @style.Style = @style.Style::new(fg=@theme.warn)

///|
let net_up_style : @style.Style = @style.Style::new(fg=@theme.cool)

///|
let net_style : @style.Style = @style.Style::new(fg=@theme.accent_alt)

///|
let hot_style : @style.Style = @style.Style::new(fg=@theme.bad, bold=true)

///|
fn repeat(glyph : String, count : Int32) -> String {
  let out = StringBuilder()
  for _ in 0..<count {
    out.write_string(glyph)
  }
  out.to_string()
}

///|
/// A meter as a thin line: the reading in its colour, the rest as a hairline,
/// so meters on neighbouring rows stay apart.
fn bars(percent : Int32, width : Int32, style : @style.Style) -> @strip.Strip {
  let filled = width * percent / 100
  @strip.Strip::join([
    @strip.Strip::of(repeat("━", filled), style),
    @strip.Strip::of(repeat("─", width - filled), @theme.edge),
  ])
}

///|
/// The shades of a small chart, one per reading.
let shades : Array[String] = [
  "▁", "▂", "▃", "▄", "▅", "▆", "▇", "█",
]

///|
impl @widget.Widget for Monitor with fn render_line(self, row, size) {
  let width = size.width
  let height = size.height
  if width < 40 {
    return @strip.Strip::blank(width, @style.default)
  }
  let left_width = width * 44 / 100
  let right_width = width - left_width - 2
  if row == 0 {
    return @theme.band(
      "moonetui",
      subject="top",
      note="load 0.42 0.31 0.28 · up " +
        (self.tick + 3).to_string() +
        "s · " +
        (if self.held { "held" } else { "live" }),
      width~,
    )
  }
  if row == 1 {
    return @theme.rule(width~)
  }
  if row == height - 1 {
    return @theme.keys(
      [("↑↓", "process"), ("s", "sort"), ("space", "hold"), ("q", "quit")],
      width~,
    )
  }
  let body = row - 2
  if body == 0 {
    return @strip.Strip::join([
      @theme.head("cores", count="8", width=left_width, active=true),
      @strip.Strip::blank(2, @style.Style::new()),
      @theme.head("memory & net", width=right_width, active=true),
    ]).crop(0, width)
  }
  // The cores, one bar each, down the left.
  let core_row = body - 1
  if core_row < 8 {
    let load = core_load(core_row, self.tick)
    let left = @strip.Strip::join([
      @strip.Strip::of(" cpu" + core_row.to_string() + " ", label_style),
      bars(load, left_width - 12, cpu_style),
      @strip.Strip::of(" " + load.to_string() + "%", label_style),
    ])
    // The right side puts memory, swap and the two network charts beside them.
    let right = match core_row {
      0 =>
        @strip.Strip::join([
          @strip.Strip::of(" mem ", label_style),
          bars(memory(self.tick), right_width - 10, mem_style),
          @strip.Strip::of(
            " " + memory(self.tick).to_string() + "%",
            label_style,
          ),
        ])
      1 =>
        @strip.Strip::join([
          @strip.Strip::of(" swp ", label_style),
          bars(swap(self.tick), right_width - 10, swp_style),
          @strip.Strip::of(" " + swap(self.tick).to_string() + "%", label_style),
        ])
      2 =>
        @strip.Strip::join([
          @strip.Strip::of(" net up   ", label_style),
          @strip.Strip::of(self.chart(right_width - 12, 0), net_up_style),
        ])
      3 =>
        @strip.Strip::join([
          @strip.Strip::of(" net down ", label_style),
          @strip.Strip::of(self.chart(right_width - 12, 5), net_style),
        ])
      _ => @strip.Strip::blank(right_width, label_style)
    }
    return @strip.Strip::join([
      left,
      @strip.Strip::blank(2, @style.Style::new()),
      right,
    ])
  }
  // The processes: what is busy, how busy, and how much it holds.
  let table_top = 10
  let sort_label = match self.sort_by {
    0 => "by cpu"
    1 => "by mem"
    _ => "by pid"
  }
  if body == table_top {
    return @theme.head(
      "processes",
      count="15 · " + sort_label,
      width~,
      active=true,
    )
  }
  if body == table_top + 1 {
    return @strip.Strip::join([
      @strip.Strip::of("  pid    name            cpu   mem", label_style),
    ])
  }
  let names : Array[String] = [
    "moonc", "node", "postgres", "redis", "chrome", "kernel_task", "WindowServer",
    "launchd", "sshd", "dockerd", "containerd", "prometheus", "kworker/0:1", "mds_stores",
    "powerd",
  ]
  let order : Array[Int32] = Array::makei(names.length(), i => i)
  order.sort_by((a, b) => {
    match self.sort_by {
      0 => core_load(b * 3, self.tick) - core_load(a * 3, self.tick)
      1 => memory(self.tick) - b * 4 - (memory(self.tick) - a * 4)
      _ => a - b
    }
  })
  let index = body - table_top - 2
  if index >= 0 && index < names.length() {
    let proc_id = order[index]
    let load = core_load(proc_id * 3, self.tick)
    let mem = memory(self.tick) - proc_id * 4
    let here = index == self.pick
    let row_bg = if here { @theme.cursor } else { @style.Style::new() }
    let style = if here {
      @theme.cursor
    } else if load > 70 {
      hot_style
    } else {
      value_style
    }
    let name_st = if here { @theme.cursor } else { value_style }
    let lbl_st = if here { @theme.cursor } else { label_style }
    return @strip.Strip::join([
      @strip.Strip::of(
        if here {
          "▌"
        } else {
          " "
        },
        if here {
          @theme.marker
        } else {
          label_style
        },
      ),
      @strip.Strip::of(" " + (1200 + proc_id * 17).to_string() + "   ", lbl_st),
      @strip.Strip::of(pad(names[proc_id], 15), name_st),
      @strip.Strip::of(pad(load.to_string() + "%", 5), style),
      @strip.Strip::of(pad(mem.to_string() + "%", 5), lbl_st),
      bars(load, 20, if load > 70 { hot_style } else { cpu_style }),
    ]).pad_to(width, row_bg)
  }
  @strip.Strip::blank(width, @style.default)
}

///|
fn pad(text : String, width : Int32) -> String {
  let pad = width - @strip.str_cells(text)
  if pad > 0 {
    text + repeat(" ", pad)
  } else {
    text
  }
}

///|
/// A sparkline of the network over the last `width` readings.
fn Monitor::chart(self : Monitor, width : Int32, offset : Int32) -> String {
  let out = StringBuilder()
  for x in 0..<width {
    let reading = net(self.tick - width + x, offset)
    let level = if reading > 7 { 7 } else { reading }
    out.write_string(shades[level])
  }
  out.to_string()
}

///|
impl @widget.Widget for Monitor with fn hint(_self, size) {
  @geom.Size::new(size.width, 18)
}

///|
impl @widget.Widget for Monitor with fn focusable(_self) {
  true
}

///|
impl @widget.Widget for Monitor with fn handle(self, ctx, msg) {
  match msg {
    Key(key) =>
      match key.code {
        Char(32) => {
          self.toggle()
          ctx.repaint()
          true
        }
        Char(115) => {
          self.sort_by = (self.sort_by + 1) % 3
          ctx.repaint()
          true
        }
        Up | Char(107) => {
          if self.pick > 0 {
            self.pick = self.pick - 1
          }
          ctx.repaint()
          true
        }
        Down | Char(106) => {
          if self.pick < 14 {
            self.pick = self.pick + 1
          }
          ctx.repaint()
          true
        }
        Home => {
          self.pick = 0
          ctx.repaint()
          true
        }
        End => {
          self.pick = 14
          ctx.repaint()
          true
        }
        _ => false
      }
    Mouse(m) =>
      match m.kind {
        ScrollUp => {
          if self.pick > 0 {
            self.pick = self.pick - 1
          }
          ctx.repaint()
          true
        }
        ScrollDown => {
          if self.pick < 14 {
            self.pick = self.pick + 1
          }
          ctx.repaint()
          true
        }
        Down if m.button == 0 => {
          let idx = m.y - 14
          if idx >= 0 && idx < 15 {
            self.pick = idx
            ctx.repaint()
            true
          } else {
            false
          }
        }
        _ => false
      }
    _ => false
  }
}

///|
pub fn sheet() -> @design.Stylesheet {
  @theme.sheet()
}

///|
pub struct Screen {
  root : @app.Node
  monitor : Monitor
}

///|
pub fn Screen::new() -> Screen {
  let monitor = Monitor::new()
  let root = @app.column(0, [
    @app.leaf(1, monitor, box=@layout.Box::new(extent=Frac(1))),
  ])
  { root, monitor, }
}
