import { afterAll, beforeAll, expect, test } from "bun:test";
import { mkdir } from "node:fs/promises";
import { join } from "node:path";
import { openApp, report, startRex, status, type TestRex } from "./server";

const LUA = join(import.meta.dir, "../rex/lua");
let server: TestRex;
let den: string;

async function output(...args: string[]): Promise<string> {
  const child = server.rex(...args);
  const text = await child.stdout.text();
  if ((await child.exited) !== 0) throw new Error(`rex ${args.join(" ")}: ${await child.stderr.text()}`);
  return text;
}

async function sessionId(label: string): Promise<string> {
  const { sessions } = JSON.parse(await output("ls", "--json"));
  return sessions.find((session: { label: string }) => session.label === label).session_id;
}

async function call(method: string, args: object = {}): Promise<string> {
  return output("block", "call", "-s", "home", "-b", den, method, JSON.stringify(args));
}

// Waits for the den to show the text, because it redraws on its own time.
async function screenWith(text: string, seconds = 6): Promise<string> {
  let screen = "";
  for (let i = 0; i < seconds * 10; i++) {
    screen = await output("capture", "-s", "home", "-b", den);
    if (screen.includes(text)) return screen;
    await Bun.sleep(100);
  }
  throw new Error(`the den never showed "${text}":\n${screen}`);
}

async function click(text: string): Promise<void> {
  const y = (await screenWith(text)).split("\n").findIndex(line => line.includes(text));
  const event = { type: "mouse", payload: { action: "press", button: "left", x: 5, y } };
  await output("api", "call", "block.event", JSON.stringify({ session_id: await sessionId("home"), block_id: den, event }));
}

async function press(key: string): Promise<void> {
  await output("send-key", "-s", "home", "-b", den, key);
}

beforeAll(async () => {
  server = await startRex(`package.path = "${LUA}/?.lua;${LUA}/?/init.lua;" .. package.path; require("crex").setup()`);
  await output("new", "home", "--shell=none", "--", "sleep", "60");
  await output("new", "api", "--shell=none", "--", "sh", "-c", report("blocked", "Ship it?"));
  await mkdir(join(server.dir, "nest"));
  await Bun.$`git init -q && touch egg shell`.cwd(join(server.dir, "nest"));
  for (const name of ["left", "right"]) await output("new", name, "--shell=none", "--cwd", join(server.dir, "nest"), "--", "sleep", "60");
  // Rex starts the plugin in the background.
  for (let i = 0; i < 60 && !(await output("block", "types")).includes("claxx.crex.den"); i++) await Bun.sleep(100);
  await output("do", "-s", "home", "crex_den");
  const { blocks } = JSON.parse(await output("block", "ls", "-s", "home", "--json"));
  den = blocks.find((block: { flavor: string }) => block.flavor === "claxx.crex.den").block_id;
  await call("resize", { columns: 40, rows: 24 }); // A block draws once it has a size.
}, 20_000);
afterAll(() => server.stop());

test("a session shows what it is waiting for", async () => {
  const screen = await screenWith("Ship it?");
  expect(screen).toMatch(/! api/);
}, 10_000);

test("grouping a session draws the group and saves it", async () => {
  await call("group", { session_id: await sessionId("api"), name: "Atlas / Harbor" });
  expect(await screenWith("Atlas / Harbor")).toContain("AH");

  const saved = await Bun.file(join(server.dir, "xdg/rex/crex/den.json")).json();
  expect(saved.groups).toEqual([
    { name: "Atlas / Harbor", badge: "AH", color: "#2fd6b5", sessions: [await sessionId("api")] },
  ]);
}, 10_000);

test("a key moves the selection", async () => {
  await screenWith("Atlas / Harbor");
  await press("j");
  expect(await screenWith("›   ! api")).toContain("Atlas / Harbor");
}, 10_000);

test("enter asks the app to go to the session", async () => {
  const app = await openApp(server, await sessionId("home"));
  await app.press(den, "enter");
  expect(await app.asked).toEqual({ action: "session.select", args: { session_id: await sessionId("api"), window_id: expect.any(String) } });
  app.close();
}, 10_000);

test("clicking a group closes it, and it still says something needs you", async () => {
  await click("Atlas / Harbor");
  const screen = await screenWith("▸");
  expect(screen).not.toContain("Ship it?");
  expect(screen).toMatch(/Atlas \/ Harbor.*! 1/);
}, 10_000);

test("sessions show their changed files, and r groups the ones that share a repository", async () => {
  expect(await screenWith("±2", 15)).toMatch(/left +±2/);
  await press("r");
  expect(await screenWith("▾  NE  nest")).toMatch(/nest +2/);
}, 20_000);

test("a shows a question and sends one answer", async () => {
  const got = join(server.dir, "got");
  await output("new", "ask", "--shell=none", "--", "sh", "-c",
    `stty -icanon -echo; echo 'Hatch the egg?'; ${status("blocked", "One question")}; dd bs=1 count=2 of=${got} 2>/dev/null; sleep 60`);
  await screenWith("One question");
  await click("! ask");
  await press("a");
  await screenWith("Hatch the egg?");
  await press("1");
  await screenWith("Sent 1 to ask.");
  await press("1"); // The view is closed, so this goes nowhere.
  await Bun.sleep(1000);
  expect(await Bun.file(got).text()).toBe("1");
}, 20_000);

test("an answer isn't sent when the screen has changed", async () => {
  const got = join(server.dir, "refused");
  await output("new", "busy", "--shell=none", "--", "sh", "-c",
    `stty -icanon -echo; ${status("blocked", "Moving question")}; (i=0; while :; do i=$((i+1)); echo $i; sleep 0.1; done) & dd bs=1 count=1 of=${got} 2>/dev/null; sleep 60`);
  await screenWith("Moving question");
  await click("! busy");
  await press("a");
  await screenWith("answer · enter accept");
  await Bun.sleep(1000);
  await press("1");
  await screenWith("The screen changed. Look again.");
  await Bun.sleep(1000);
  expect(await Bun.file(got).text()).toBe("");
  await press("escape");
  await screenWith("C-Rex Den");
}, 20_000);

test("a closed den stops asking about your sessions", async () => {
  async function scans(): Promise<number> {
    const log = await Bun.file(join(server.dir, "rex.log")).text();
    return log.split("\n").filter(line => line.includes("plugin=claxx.crex ") && line.includes("netapi_method=session.list ")).length;
  }
  expect(await scans()).toBeGreaterThan(0);
  await output("block", "close", den);
  await Bun.sleep(1000); // A scan may be under way.
  const before = await scans();
  await Bun.sleep(5000);
  expect(await scans()).toBe(before);
}, 15_000);
