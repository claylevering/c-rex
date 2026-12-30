import { afterAll, beforeAll, expect, test } from "bun:test";
import { join } from "node:path";
import { report, startRex, type TestRex } from "./server";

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
async function screenWith(text: string): Promise<string> {
  let screen = "";
  for (let i = 0; i < 60; i++) {
    screen = await output("capture", "-s", "home", "-b", den);
    if (screen.includes(text)) return screen;
    await Bun.sleep(100);
  }
  throw new Error(`the den never showed "${text}":\n${screen}`);
}

beforeAll(async () => {
  server = await startRex(`package.path = "${LUA}/?.lua;${LUA}/?/init.lua;" .. package.path; require("crex").setup()`);
  await output("new", "home", "--shell=none", "--", "sleep", "60");
  await output("new", "api", "--shell=none", "--", "sh", "-c", report("blocked", "Ship it?"));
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
  await output("send-key", "-s", "home", "-b", den, "j");
  expect(await screenWith("›   ! api")).toContain("Atlas / Harbor");
}, 10_000);

test("clicking a group closes it, and it still says something needs you", async () => {
  await screenWith("Atlas / Harbor");
  const event = { type: "mouse", payload: { action: "press", button: "left", x: 5, y: 2 } };
  await output("api", "call", "block.event", JSON.stringify({ session_id: await sessionId("home"), block_id: den, event }));
  const screen = await screenWith("▸");
  expect(screen).not.toContain("Ship it?");
  expect(screen).toMatch(/Atlas \/ Harbor.*! 1/);
}, 10_000);
