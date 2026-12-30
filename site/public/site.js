const root = document.documentElement;
const bar = document.querySelector(".bar");
const toggle = document.querySelector("#toggle-menu");
toggle.hidden = false;
function menu(open) {
  bar.classList.toggle("open", open);
  toggle.setAttribute("aria-expanded", String(open));
}
toggle.addEventListener("click", () => {
  const open = !bar.classList.contains("open");
  menu(open);
  if (open) bar.querySelector("nav a").focus();
});
document.addEventListener("click", e => {
  if (!toggle.contains(e.target)) menu(false);
});
document.addEventListener("keydown", e => {
  if (e.key === "Escape" && bar.classList.contains("open")) {
    menu(false);
    toggle.focus();
  }
});
// WebKit can blur a menu link on pointerdown before it receives the click.
document.addEventListener("focusin", e => {
  if (!bar.contains(e.target)) menu(false);
});

const motion = document.querySelector(".motion");
const dino = document.querySelector(".mascot");
let reaction;
function cheer() {
  clearTimeout(reaction);
  dino.classList.add("petted");
  reaction = setTimeout(() => dino.classList.remove("petted"), 1550);
}

const reduced = matchMedia("(prefers-reduced-motion: reduce)");
function moving(on) {
  root.classList.toggle("moving", on);
  const label = on ? "Pause animations" : "Play animations";
  motion.setAttribute("aria-label", label);
  motion.title = label;
}
if (motion) {
  let paused = false;
  try { paused = localStorage.getItem("crex-paused") === "true"; } catch {}
  moving(!paused && !reduced.matches);
  motion.hidden = false;
  motion.addEventListener("click", () => {
    paused = root.classList.contains("moving");
    moving(!paused);
    try { localStorage.setItem("crex-paused", String(paused)); } catch {}
  });
  reduced.addEventListener("change", () => moving(!paused && !reduced.matches));

  const pupil = dino.querySelector(".pupil");
  dino.disabled = false;
  dino.addEventListener("pointermove", e => {
    if (!root.classList.contains("moving") || e.pointerType !== "mouse") return;
    const box = dino.getBoundingClientRect();
    const x = (e.clientX - box.left) / box.width - .59;
    const y = (e.clientY - box.top) / box.height - .22;
    pupil.setAttribute("transform", `translate(${x * 20} ${y * 16})`);
  });
  dino.addEventListener("pointerleave", () => pupil.removeAttribute("transform"));
  dino.addEventListener("click", cheer);
}

const filters = document.querySelector(".filters");
if (filters) {
  filters.hidden = false;
  for (const button of filters.children) {
    button.addEventListener("click", () => {
      for (const item of filters.children) item.setAttribute("aria-pressed", String(item === button));
      for (const card of document.querySelectorAll(".card")) {
        card.hidden = button.textContent !== "All" && card.dataset.host !== button.textContent;
      }
    });
  }
}

for (const code of document.querySelectorAll("pre > code[class^='language-']")) {
  const copy = document.createElement("button");
  copy.type = "button";
  copy.title = "Copy to clipboard";
  copy.setAttribute("aria-label", copy.title);
  const status = document.createElement("span");
  status.setAttribute("role", "status");
  status.className = "copy-status";
  code.before(copy, status);
  let timer;
  copy.addEventListener("click", async () => {
    try {
      await navigator.clipboard.writeText(code.textContent.trimEnd());
      copy.classList.add("done");
      status.textContent = "Copied";
      cheer();
    } catch {
      const range = document.createRange();
      range.selectNodeContents(code);
      const selection = getSelection();
      selection.removeAllRanges();
      selection.addRange(range);
      status.textContent = "Selected · copy manually";
    }
    clearTimeout(timer);
    timer = setTimeout(() => {
      copy.classList.remove("done");
      status.textContent = "";
    }, 2000);
  });
}
