// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
extern "js" fn js_cols(host : Host) -> Int32 =
  #| (s) => s.cols

///|
extern "js" fn js_rows(host : Host) -> Int32 =
  #| (s) => s.rows

///|
extern "js" fn js_cleared(host : Host) -> Bool =
  #| (s) => { const was = s.cleared; s.cleared = false; return was; }

///|
extern "js" fn js_now() -> Int32 =
  #| () => (performance.now() | 0)

///|
extern "js" fn js_modes(
  host : Host,
  report : Bool,
  motion : Int32,
  sgr : Bool,
  paste : Bool,
) -> Unit =
  #| (s, report, motion, sgr, paste) => {
  #|   s.report = report; s.motion = motion; s.sgr = sgr; s.paste = paste;
  #| }

///|
extern "js" fn js_draw(
  host : Host,
  x : Int32,
  y : Int32,
  width : Int32,
  text : String,
  fg : String,
  bg : String,
  flags : Int32,
) -> Unit =
  #| (s, x, y, width, text, fg, bg, flags) => {
  #|   const ctx = s.ctx;
  #|   const x0 = Math.round(x * s.cw), x1 = Math.round((x + width) * s.cw);
  #|   const y0 = y * s.ch, y1 = y0 + s.ch;
  #|   const reverse = flags & 32;
  #|   ctx.fillStyle = bg || (reverse ? s.fg : s.bg);
  #|   ctx.fillRect(x0, y0, x1 - x0, y1 - y0);
  #|   const ink = fg || (reverse ? s.bg : s.fg);
  #|   ctx.globalAlpha = flags & 2 ? 0.55 : 1;
  #|   ctx.fillStyle = ink;
  #|   ctx.strokeStyle = ink;
  #|   if (!globalThis.__moonetui_glyphs(ctx, text, x0, y0, x1, y1) && text !== " ") {
  #|     ctx.font = (flags & 4 ? "italic " : "") + (flags & 1 ? "bold " : "") + s.px + "px " + s.family;
  #|     ctx.fillText(text, x0, y0 + s.ch / 2 + 1);
  #|   }
  #|   const line = Math.max(1, Math.round(s.ch / 16));
  #|   if (flags & 8) ctx.fillRect(x0, y1 - line - 1, x1 - x0, line);
  #|   if (flags & 16) ctx.fillRect(x0, Math.round(y0 + s.ch / 2), x1 - x0, line);
  #|   ctx.globalAlpha = 1;
  #| }

///|
extern "js" fn js_listen(host : Host) -> Unit =
  #| (s) => {
  #|   if (s.off) return;
  #|   const el = s.el;
  #|   const enc = new TextEncoder();
  #|   const ESC = String.fromCharCode(27);
  #|   const send = (text) => { s.queue.push(enc.encode(text)); };
  #|   const fkeys = { F1: "P", F2: "Q", F3: "R", F4: "S", F5: 15, F6: 17, F7: 18, F8: 19,
  #|                   F9: 20, F10: 21, F11: 23, F12: 24 };
  #|   const csi = { ArrowUp: "A", ArrowDown: "B", ArrowRight: "C", ArrowLeft: "D", Home: "H", End: "F" };
  #|   const tilde = { Insert: 2, Delete: 3, PageUp: 5, PageDown: 6 };
  #|   const onKey = (ev) => {
  #|     const k = ev.key;
  #|     const mods = 1 + (ev.shiftKey ? 1 : 0) + (ev.altKey ? 2 : 0) + (ev.ctrlKey ? 4 : 0);
  #|     const m = mods > 1 ? ";" + mods : "";
  #|     if (k in csi) send(ESC + (mods > 1 ? "[1" + m : "[") + csi[k]);
  #|     else if (k in tilde) send(ESC + "[" + tilde[k] + m + "~");
  #|     else if (k in fkeys) {
  #|       const f = fkeys[k];
  #|       if (typeof f === "string") send(ESC + (mods > 1 ? "[1" + m : "O") + f);
  #|       else send(ESC + "[" + f + m + "~");
  #|     } else if (k === "Enter") send("\r");
  #|     else if (k === "Tab") send(ev.shiftKey ? ESC + "[Z" : "\t");
  #|     else if (k === "Backspace") send(String.fromCharCode(127));
  #|     else if (k === "Escape") send(ESC);
  #|     else if ([...k].length === 1) {
  #|       if (ev.metaKey) return;
  #|       if (ev.ctrlKey && !ev.altKey) {
  #|         const c = k.toUpperCase().charCodeAt(0);
  #|         if (c >= 64 && c <= 95) send(String.fromCharCode(c - 64));
  #|         else if (k === " ") send(String.fromCharCode(0));
  #|         else return;
  #|       } else send((ev.altKey ? ESC : "") + k);
  #|     } else return;
  #|     ev.preventDefault();
  #|   };
  #|   const onPaste = (ev) => {
  #|     const text = (ev.clipboardData || globalThis.clipboardData).getData("text");
  #|     send(s.paste ? ESC + "[200~" + text + ESC + "[201~" : text);
  #|     ev.preventDefault();
  #|   };
  #|   const cell = (ev) => {
  #|     const r = el.getBoundingClientRect();
  #|     const x = Math.min(s.cols - 1, Math.max(0, Math.floor((ev.clientX - r.left) / s.cw)));
  #|     const y = Math.min(s.rows - 1, Math.max(0, Math.floor((ev.clientY - r.top) / s.ch)));
  #|     return [x + 1, y + 1];
  #|   };
  #|   const mouse = (ev, button, release) => {
  #|     const [x, y] = cell(ev);
  #|     const b = button + (ev.shiftKey ? 4 : 0) + (ev.altKey ? 8 : 0) + (ev.ctrlKey ? 16 : 0);
  #|     if (s.sgr) send(ESC + "[<" + b + ";" + x + ";" + y + (release ? "m" : "M"));
  #|     else send(ESC + "[M" + String.fromCharCode(32 + (release ? 3 : b), 32 + x, 32 + y));
  #|   };
  #|   const onDown = (ev) => {
  #|     el.focus();
  #|     if (!s.report) return;
  #|     s.held = ev.button;
  #|     mouse(ev, ev.button, false);
  #|     ev.preventDefault();
  #|   };
  #|   const onUp = (ev) => {
  #|     if (!s.report || s.held < 0) return;
  #|     mouse(ev, s.held, true);
  #|     s.held = -1;
  #|   };
  #|   const onMove = (ev) => {
  #|     if (!s.report || s.motion === 0 || (s.motion === 1 && s.held < 0)) return;
  #|     const at = cell(ev).join(";");
  #|     if (at === s.last) return;
  #|     s.last = at;
  #|     mouse(ev, 32 + (s.held < 0 ? 3 : s.held), false);
  #|   };
  #|   const onWheel = (ev) => {
  #|     if (!s.report || document.activeElement !== el || ev.deltaY === 0) return;
  #|     mouse(ev, ev.deltaY < 0 ? 64 : 65, false);
  #|     ev.preventDefault();
  #|   };
  #|   const onMenu = (ev) => { if (s.report) ev.preventDefault(); };
  #|   const watch = new ResizeObserver(() => s.measure());
  #|   el.addEventListener("keydown", onKey);
  #|   el.addEventListener("paste", onPaste);
  #|   el.addEventListener("pointerdown", onDown);
  #|   el.addEventListener("pointerup", onUp);
  #|   el.addEventListener("pointermove", onMove);
  #|   el.addEventListener("wheel", onWheel, { passive: false });
  #|   el.addEventListener("contextmenu", onMenu);
  #|   watch.observe(el);
  #|   s.off = () => {
  #|     el.removeEventListener("keydown", onKey);
  #|     el.removeEventListener("paste", onPaste);
  #|     el.removeEventListener("pointerdown", onDown);
  #|     el.removeEventListener("pointerup", onUp);
  #|     el.removeEventListener("pointermove", onMove);
  #|     el.removeEventListener("wheel", onWheel);
  #|     el.removeEventListener("contextmenu", onMenu);
  #|     watch.disconnect();
  #|   };
  #| }

///|
extern "js" fn js_unlisten(host : Host) -> Unit =
  #| (s) => {
  #|   if (!s.off) return;
  #|   s.off();
  #|   s.off = null;
  #| }

///|
extern "js" fn js_report_resize(
  host : Host,
  cols : Int32,
  rows : Int32,
) -> Unit =
  #| (s, cols, rows) => {
  #|   s.queue.push(new TextEncoder().encode(String.fromCharCode(27) + "[48;" + rows + ";" + cols + "t"));
  #| }

///|
extern "js" fn js_drain(host : Host) -> Bytes =
  #| (s) => {
  #|   if (s.queue.length === 0) return new Uint8Array(0);
  #|   let total = 0;
  #|   for (const c of s.queue) total += c.length;
  #|   const out = new Uint8Array(total);
  #|   let at = 0;
  #|   for (const c of s.queue) { out.set(c, at); at += c.length; }
  #|   s.queue.length = 0;
  #|   return out;
  #| }

///|
/// Call `tick` once per animation frame for as long as it returns true.
pub fn pump(tick : () -> Bool) -> Unit {
  js_pump(tick)
}

///|
extern "js" fn js_pump(tick : () -> Bool) -> Unit =
  #| (tick) => {
  #|   const run = () => { if (tick()) requestAnimationFrame(run); };
  #|   requestAnimationFrame(run);
  #| }

///|
pub extend WebTty with @driver.Driver::{
  flush,
  start,
  now,
  stop,
  size,
  poll,
  write,
}
