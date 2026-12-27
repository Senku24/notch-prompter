// The prompter on this page follows the same rules as the app: lines hold still while they are read,
// the pointer halves the speed, a click pauses, scrolling moves through the script.
const $ = (s, root = document) => root.querySelector(s), $$ = (s, root = document) => [...root.querySelectorAll(s)];
const calm = matchMedia("(prefers-reduced-motion: reduce)"), touch = matchMedia("(hover: none) and (pointer: coarse)");
const copy = JSON.parse($("#copy").textContent);

/* ---------- Prompter ---------- */
const box = $(".prompter"), linesBox = $(".lines"), count = $(".count"), fill = $(".fill"), left = $(".left"), toggle = $(".toggle");
const LINE = 32, ruler = document.createElement("canvas").getContext("2d");
const p = { text: "", lines: [], weights: [], total: 0, at: 0, shown: 0, wpm: 140, paused: false, hover: false, countdown: 0, closed: false, doneAt: 0, onEnd: null };

const words = t => t.split(/\s+/).filter(Boolean);
// Some languages write without spaces, so long runs are counted and broken by the browser's own rules.
const cut = (t, by) => window.Intl?.Segmenter ? [...new Intl.Segmenter(undefined, { granularity: by }).segment(t)] : [...t].map(segment => ({ segment, isWordLike: true }));
const spaceless = /[\u0e00-\u0eff\u1000-\u109f\u1780-\u17ff\u3040-\u30ff\u3400-\u9fff]/;
const tally = t => words(t).reduce((n, w) => n + (w.length > 12 || spaceless.test(w) ? Math.max(1, cut(w, "word").filter(s => s.isWordLike).length) : 1), 0);
function wrap(text) {
  ruler.font = `600 ${innerWidth <= 820 ? 20 : 22}px -apple-system, BlinkMacSystemFont, "SF Pro Text", "Helvetica Neue", "Segoe UI", sans-serif`;
  const max = linesBox.clientWidth - 40, out = [];
  for (const part of text.split("\n")) {
    let line = "";
    const wide = t => ruler.measureText(t).width > max;
    const pieces = words(part).flatMap(w => {
      if (!wide(w)) return [w];
      const bits = [""];
      for (const { segment } of cut(w, "grapheme")) wide(bits.at(-1) + segment) ? bits.push(segment) : bits[bits.length - 1] += segment;
      return bits;
    });
    for (const w of pieces) {
      const next = line ? line + " " + w : w;
      if (line && wide(next)) { out.push(line); line = w; } else line = next;
    }
    if (line) out.push(line);
  }
  return out;
}
function setText(text) {
  p.text = text;
  p.lines = wrap(text);
  p.weights = p.lines.map(tally);
  p.total = p.weights.reduce((a, b) => a + b, 0);
  p.at = Math.min(p.at, Math.max(0, p.total - 0.01));
  linesBox.replaceChildren(...p.lines.map(t => Object.assign(document.createElement("div"), { className: "line", textContent: t })));
  $(".script").textContent = text.replaceAll("\n", " ");
}
function read(text, { seconds = 0, onEnd = null } = {}) {
  p.at = 0; p.shown = 0; p.doneAt = 0; p.onEnd = onEnd; p.countdown = calm.matches ? 0 : seconds;
  setText(text); pause(false);
}
function pause(on) {
  p.paused = on; box.dataset.paused = on;
  toggle.setAttribute("aria-label", on ? copy.resume : copy.pause);
}
function open(on) { box.dataset.open = on; $(".inside").inert = !on; }

/** Which line rests in the reading slot; the change-over is eased around the line break. */
function slot() {
  let rest = p.at, i = 0;
  while (i < p.weights.length - 1 && rest >= p.weights[i]) rest -= p.weights[i++];
  const x = Math.min(i + rest / (p.weights[i] || 1), p.weights.length - 0.001), edge = Math.round(x), half = 0.14;
  if (calm.matches || edge < 1 || edge > p.weights.length - 1 || Math.abs(x - edge) >= half) return Math.floor(x);
  const t = (x - edge + half) / (2 * half);
  return edge - 1 + t * t * (3 - 2 * t);
}
const clock = s => `${Math.floor(s / 60)}:${String(Math.floor(s % 60)).padStart(2, "0")}`;
let last = 0;
function frame(now) {
  const dt = Math.min((now - last) / 1000, 0.1); last = now;
  if (box.dataset.open === "true") {
    if (p.countdown > 0) p.countdown -= dt;
    else if (!p.paused && !p.typing) p.at = Math.min(p.total, p.at + p.wpm / 60 * (p.hover ? 0.5 : 1) * dt);
    count.textContent = p.countdown > 0 ? Math.ceil(p.countdown) : "";
    const goal = slot();
    p.shown = calm.matches ? goal : p.shown + (goal - p.shown) * (1 - Math.exp(-dt / 0.06));
    const from = Math.floor(p.shown);
    for (let i = 0; i < p.lines.length; i++) {
      const el = linesBox.children[i], d = i - p.shown;
      if (d < -1 || d > 3.2) { if (el.style.opacity !== "0") el.style.opacity = 0; continue; }
      const steps = [1, 0.55, 0.34, 0], j = Math.max(0, Math.floor(d)), k = Math.max(0, d) - j;
      el.style.opacity = d < 0 ? Math.max(0, 1 + d) : p.countdown > 0 && i > from ? 0 : steps[j] + ((steps[j + 1] ?? 0) - steps[j]) * k;
      el.style.transform = `translateY(${d * LINE}px)`;
      el.classList.toggle("now", Math.abs(d) < 0.5);
    }
    fill.style.transform = `scaleX(${p.total ? p.at / p.total : 0})`;
    left.textContent = p.hover && !p.paused ? copy.half : clock(Math.ceil((p.total - p.at) * 60 / p.wpm));
    if (p.total && p.at >= p.total && !p.typing && !p.paused) {
      p.doneAt ||= now;
      if (now - p.doneAt > 1800) { p.doneAt = 0; p.onEnd ? p.onEnd() : p.at = 0; }
    } else p.doneAt = 0;
  }
  requestAnimationFrame(frame);
}
// A finger on the words moves the script; a tap still pauses.
let drag = null;
linesBox.addEventListener("pointerdown", e => { if (e.pointerType !== "mouse") drag = { y: e.clientY, moved: false }; });
linesBox.addEventListener("pointermove", e => {
  if (!drag) return;
  const d = drag.y - e.clientY;
  if (!drag.moved && Math.abs(d) < 6) return;
  drag.moved = true; drag.y = e.clientY; scrub(d / LINE);
});
for (const end of ["pointerup", "pointercancel"]) addEventListener(end, () => setTimeout(() => drag = null));
linesBox.addEventListener("click", () => drag?.moved ? 0 : p.countdown > 0 ? p.countdown = 0 : pause(!p.paused));
toggle.addEventListener("click", () => pause(!p.paused));
box.addEventListener("pointerenter", e => { if (e.pointerType === "mouse" && box.dataset.open === "true") { p.hover = true; box.dataset.hover = true; } });
box.addEventListener("pointerleave", () => { p.hover = false; box.dataset.hover = false; });
function scrub(delta) {
  p.countdown = 0;
  p.at = Math.min(Math.max(p.at + delta * p.total / Math.max(p.lines.length, 1), 0), Math.max(0, p.total - 0.01));
}
linesBox.addEventListener("wheel", e => { e.preventDefault(); scrub((e.deltaMode ? e.deltaY * 20 : e.deltaY) / (LINE * 2.5)); }, { passive: false });
$(".tuck").addEventListener("click", () => { p.closed = true; open(false); $(".reopen").focus({ preventScroll: true }); });
$(".reopen").addEventListener("click", () => { p.closed = false; if (p.at >= p.total) p.at = 0; open(true); pause(false); });

/* ---------- What it reads, by section ---------- */
const input = $("#line"), speed = $("#speed");
let scene = "";
const mine = () => input.value.trim() || input.placeholder;
function enter(name) {
  if (scene === name) return;
  scene = name;
  if (name === "hero") read(copy.hero);
  if (name === "play") { read(mine()); p.typing = document.activeElement === input; }
  if (name === "end") read(touch.matches ? copy.end.split("\n").slice(0, 2).join("\n") : copy.end, { onEnd: () => p.at = p.total });
  if (name !== "play") p.typing = false;
  open(name !== "tucked" && !p.closed);
}
const scenes = $$("[data-scene]");
const watcher = new IntersectionObserver(() => {
  const line = innerHeight * 0.4;
  const here = scenes.find(s => { const r = s.getBoundingClientRect(); return r.top <= line && r.bottom > line; });
  enter(here?.dataset.scene ?? "tucked");
  makeRoom();
}, { threshold: Array.from({ length: 21 }, (_, i) => i / 20) });
$$("main > section").forEach(s => watcher.observe(s));

// On a small screen the open prompter would cover the face it talks about.
const small = matchMedia("(max-width: 820px)");
function makeRoom() { if (scene === "hero" && !p.closed) open(!small.matches || scrollY < 160); }
addEventListener("scroll", makeRoom, { passive: true });

/* ---------- Your turn ---------- */
function stats() {
  const n = tally(mine());
  $(".stats").textContent = copy.stats.replace("{words}", n).replace("{time}", clock(Math.ceil(n * 60 / speed.value)));
  $("#wpm").textContent = `${speed.value} wpm`;
}
input.addEventListener("input", () => {
  stats();
  if (scene !== "play") return;
  p.typing = true; setText(mine());
  p.at = p.shown = 0;
  if (input.value.trim()) { p.at = Math.max(0, p.total - 0.5); p.shown = slot(); }      // keep the line being typed in view
});
input.addEventListener("blur", () => { if (p.typing) { p.typing = false; p.at = 0; } });
speed.addEventListener("input", () => { p.wpm = +speed.value; stats(); });
$$("[data-sample]").forEach(b => b.addEventListener("click", () => { input.value = copy.samples[b.dataset.sample]; stats(); start(); }));
function start() { scene = "play"; p.typing = false; p.closed = false; read(mine(), { seconds: 3 }); open(true); }
$(".go").addEventListener("click", start);
stats();

/* ---------- Eyes ---------- */
const call = $(".call"), pupils = $$(".pupils", call), pills = $$("[data-look]"), caption = $(".caption");
const looks = [{ x: -4, y: 21 }, { x: 25, y: 1 }, { x: 0, y: -5 }];
let look = 0, chosen = false;
function gaze(i) {
  look = i; call.dataset.gaze = i; caption.textContent = copy.gaze[i];
  pills.forEach((b, n) => b.setAttribute("aria-pressed", n === i));
  aim();
}
function aim(jitter = 0) { const l = looks[look]; pupils.forEach(e => e.style.transform = `translate(${l.x + jitter}px, ${l.y}px)`); }
pills.forEach((b, i) => b.addEventListener("click", () => { chosen = true; gaze(i); }));
gaze(0);
const blink = () => { $$(".eyes").forEach(e => { e.classList.add("blink"); setTimeout(() => e.classList.remove("blink"), 130); }); };
{
  let step = 0;
  // Reading makes eyes sweep; next to the camera the sweep is small.
  setInterval(() => calm.matches || aim([-1, 0, 1, 0][step++ % 4] * (look === 2 ? 1.5 : 7)), 420);
  setInterval(() => calm.matches || blink(), 3700);
  setInterval(() => { if (!chosen && !document.hidden && !calm.matches) gaze((look + 1) % 3); }, 3600);
}
const peek = $(".peek");
addEventListener("pointermove", e => {
  if (scene !== "end" || calm.matches) return;
  const r = peek.getBoundingClientRect(), dx = e.clientX - (r.left + r.width / 2), dy = e.clientY - (r.top + r.height / 2), d = Math.hypot(dx, dy) || 1, k = Math.min(d / 14, 20);
  $$(".pupils", peek).forEach(q => q.style.transform = `translate(${dx / d * k}px, ${dy / d * k}px)`);
}, { passive: true });

/* ---------- Voice, acted out ---------- */
const say = $(".say"), said = $$("i", say);
{
  let i = 0, wait = 0, seen = false;
  new IntersectionObserver(([e]) => seen = e.isIntersecting, { threshold: 0.4 }).observe(say);
  setInterval(() => {
    if (!seen || document.hidden || calm.matches) return;
    if (wait > 0) return void wait--;
    if (i >= said.length) { said.forEach(w => w.classList.remove("said")); i = 0; wait = 2; return say.classList.remove("talking"); }
    say.classList.add("talking");
    said[i].classList.add("said");
    if ("pause" in said[i].dataset) { wait = 5; say.classList.remove("talking"); }
    if (++i === said.length) { wait = 5; say.classList.remove("talking"); }
  }, 300);
}

/* ---------- Phones can't install a Mac app, but they can send the link ---------- */
$$(".share").forEach(b => b.addEventListener("click", async () => {
  const link = { title: document.title, url: location.origin + "/" };
  try {
    if (navigator.share) return await navigator.share(link);
    await navigator.clipboard.writeText(link.url);
    $("span", b).textContent = copy.copied;
  } catch { /* closed the share sheet */ }
}));

let width = innerWidth;
addEventListener("resize", () => { if (innerWidth !== width) { width = innerWidth; setText(p.text); } });
box.hidden = false;
enter("hero");
requestAnimationFrame(t => { last = t; frame(t); });
