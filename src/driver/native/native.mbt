// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
pub struct NativeTty {
  buffer : FixedArray[Byte]
  scratch : FixedArray[Int32]
  out : StringBuilder
  mut started : Bool
  mut raw : Bool
}

///|
pub fn NativeTty::new(buffer_size~ : Int32 = 4096) -> NativeTty {
  {
    buffer: FixedArray::make(
      if buffer_size < 64 {
        64
      } else {
        buffer_size
      },
      b'\x00',
    ),
    scratch: FixedArray::make(2, 0),
    out: StringBuilder(),
    started: false,
    raw: false,
  }
}

///|
pub impl @driver.Driver for NativeTty with fn start(self) {
  self.raw = tty_raw(true) == 0
  self.started = true
}

///|
pub impl @driver.Driver for NativeTty with fn stop(self) {
  if self.started {
    flush_out(self.out)
  }
  self.started = false
  if self.raw && tty_raw(false) != 0 {
    raise @driver.Io("cannot restore the terminal")
  }
  self.raw = false
}

///|
pub impl @driver.Driver for NativeTty with fn write(self, text) {
  if !self.started {
    raise @driver.Io("write before start")
  }
  if text.length() > 0 {
    self.out.write_string(text)
  }
}

///|
pub impl @driver.Driver for NativeTty with fn flush(self) {
  if !self.started {
    return
  }
  flush_out(self.out)
}

///|
fn flush_out(out : StringBuilder) -> Unit raise @driver.Refused {
  let text = out.to_string()
  if text.length() == 0 {
    return
  }
  out.reset()
  let bytes = @utf8.encode(text[:])
  if bytes.length() == 0 {
    return
  }
  if tty_write(bytes, bytes.length()) < 0 {
    raise @driver.Io("cannot write to the terminal")
  }
}

///|
pub impl @driver.Driver for NativeTty with fn size(self) {
  if tty_size(self.scratch) != 0 {
    return @geom.Size::new(80, 24)
  }
  @geom.Size::new(self.scratch[0], self.scratch[1])
}

///|
pub impl @driver.Driver for NativeTty with fn poll(self, timeout) {
  let got = tty_read(self.buffer, self.buffer.length(), timeout)
  if got < 0 {
    raise @driver.Io("cannot read from the terminal")
  }
  if got == 0 {
    return b""
  }
  Bytes::from_array(self.buffer[0:got])
}

///|
pub impl @driver.Driver for NativeTty with fn now(_self) {
  tty_now()
}

///|
pub fn NativeTty::is_raw(self : NativeTty) -> Bool {
  self.raw
}

///|
pub fn run(step : () -> Bool raise) -> Unit raise {
  while step() {

  }
}

///|
extern "C" fn tty_raw(on : Bool) -> Int32 = "moonetui_tty_raw"

///|
#borrow(text)
extern "C" fn tty_write(text : Bytes, len : Int32) -> Int32 = "moonetui_tty_write"

///|
#borrow(buf)
extern "C" fn tty_read(
  buf : FixedArray[Byte],
  len : Int32,
  timeout : Int32,
) -> Int32 = "moonetui_tty_read"

///|
#borrow(out)
extern "C" fn tty_size(out : FixedArray[Int32]) -> Int32 = "moonetui_tty_size"

///|
extern "C" fn tty_now() -> Int32 = "moonetui_tty_now"

///|
pub extend NativeTty with @driver.Driver::{
  flush,
  start,
  now,
  stop,
  size,
  poll,
  write,
}
