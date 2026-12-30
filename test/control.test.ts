import { afterAll, beforeAll, expect, test } from "bun:test";
import { join } from "node:path";
import { openApp, report, startRex, type TestApp, type TestRex } from "./server";

const LUA = join(import.meta.dir, "../rex/lua");
let server: TestRex;
let room: string;
let pane: string;
let app: TestApp;

async function output(...args: string[]): Promise<string> {
  const child = server.rex(...args);
  const text = await child.stdout.text();
  if ((await child.exited) !== 0) throw new Error(`rex ${args.join(" ")}: ${await child.stderr.text()}`);
  return text;
}

async function merge(by: string, changes: object): Promise<void> {
  const file = join(server.dir, "changes.json");
  await Bun.write(file, JSON.stringify(changes));
  await output("block", "call", "-s", "nest", "-b", room, "merge", JSON.stringify({ file, by }));
}

async function saved(): Promise<any> {
  return Bun.file(join(server.dir, "xdg/rex/crex/run.json")).json();
}

// Waits for a change to the saved file, because a key press returns before the room is done with it.
async function savedWith(isThere: (run: any) => unknown): Promise<any> {
  for (let i = 0; i < 60; i++) {
    const run = await saved();
    if (isThere(run)) return run;
    await Bun.sleep(100);
  }
  throw new Error(`the room never saved it:\n${JSON.stringify(await saved())}`);
}

// Waits for the room to show the text, because it redraws on its own time.
async function screenWith(text: string): Promise<string> {
  let screen = "";
  for (let i = 0; i < 60; i++) {
    screen = await output("capture", "-s", "nest", "-b", room);
    if (screen.includes(text)) return screen;
    await Bun.sleep(100);
  }
  throw new Error(`the room never showed "${text}":\n${screen}`);
}

beforeAll(async () => {
  server = await startRex(`package.path = "${LUA}/?.lua;${LUA}/?/init.lua;" .. package.path; require("crex").setup()`);
  await output("new", "nest", "--shell=none", "--", "sleep", "60");
  pane = JSON.parse(await output("run", "-s", "nest", "--json", "--shell=none", "--", "sh", "-c", report("blocked", "Lift it?"))).block_ids[0];
  // Rex starts the plugin in the background.
  for (let i = 0; i < 60 && !(await output("block", "types")).includes("claxx.crex-control.room"); i++) await Bun.sleep(100);
  await output("do", "-s", "nest", "crex_control");
  const { blocks } = JSON.parse(await output("block", "ls", "-s", "nest", "--json"));
  room = blocks.find((block: { flavor: string }) => block.flavor === "claxx.crex-control.room").block_id;
  await output("block", "call", "-s", "nest", "-b", room, "resize", JSON.stringify({ columns: 56, rows: 34 })); // A block draws once it has a size.
  const { sessions } = JSON.parse(await output("ls", "--json"));
  app = await openApp(server, sessions[0].session_id);
}, 20_000);
afterAll(async () => {
  app?.close();
  await server.stop();
});

test("the room leads with the intent, then questions, results and each orchestrator's tasks", async () => {
  await merge("Initiative Manager", {
    meta: { state: {
      title: "Move the nest",
      intent: "Every egg ends up somewhere warm. Slow is fine.",
      results: [{ text: "All eggs are in the new nest", met: false }],
      rules: [],
      orchestrators: [{ id: "eggs", name: "Eggs", goal: "Nothing cracks." }],
    } },
    tasks: {
      "eggs-1": { orchestrator: "eggs", ord: 10, title: "Carry the eggs", worker: "Pip", status: "todo", deps: [], notes: "Two trips." },
      "eggs-2": { orchestrator: "eggs", ord: 20, title: "Leave the old nest", status: "todo", gate: true, deps: ["eggs-1"] },
      lost: { orchestrator: "egs", ord: 30, title: "Count the shells", status: "todo" },
    },
    questions: { q1: { num: 1, text: "Who tells the herd?", options: ["The owner", "Nobody"], status: "open" } },
  });
  const screen = await screenWith("Move the nest");
  const order = ["Every egg ends up", "? Who tells the herd?", "Results", "All eggs are in", "Eggs", "Carry the eggs", "Nobody's yet", "Count the shells"];
  const places = order.map(text => screen.indexOf(text));
  expect(places).not.toContain(-1);
  expect(places).toEqual(places.toSorted((a, b) => a - b));
  expect(screen).not.toContain("GO?");
  const { meta, tasks } = await saved();
  expect([meta.state.rules, tasks["eggs-1"].deps]).toEqual([[], []]);
}, 10_000);

test("an uneasy worker stands out until its task moves on", async () => {
  await merge("Eggs", { tasks: { "eggs-1": { status: "doing", feeling: "worried", because: "one is wobbling", notes: "First trip." } } });
  expect(await screenWith("1 uneasy")).toMatch(/◐ Carry the eggs +Pip >_</);
  const run = await saved();
  expect(run.tasks["eggs-1"].notes).toMatch(/^Two trips\.\n— Eggs .+: First trip\.$/);
  expect(run.tasks["eggs-1"].started).toBeTruthy();
  expect(Object.values<any>(run.log).map(entry => entry.text)).toEqual(["eggs-1 doing: Carry the eggs"]);

  await merge("Eggs", { tasks: { "eggs-1": { status: "review" } } });
  await screenWith("◆ Carry the eggs");
  expect((await saved()).tasks["eggs-1"].feeling).toBeUndefined();
}, 10_000);

test("a pane that waits for an answer speaks for its worker", async () => {
  await merge("Eggs", { tasks: { "eggs-1": { pane, feeling: "happy" } } });
  await screenWith("Pip ?_?");
}, 10_000);

test("a gate is due once the tasks before it are done", async () => {
  await merge("Eggs", { tasks: { "eggs-1": { status: "done" } } });
  await screenWith("! GO? Leave the old nest");
}, 10_000);

test("a mistake in a file changes nothing", async () => {
  const before = await saved();
  await expect(merge("Eggs", { tasks: { "eggs-1": { status: "todo" }, "eggs-2": { feeling: "meh" } } })).rejects.toThrow("Unknown feeling meh");
  expect(await saved()).toEqual(before);
}, 10_000);

test("a script can't answer for the owner", async () => {
  await output("send-key", "-s", "nest", "-b", room, "2");
  await screenWith("Enter sends answer 2: Nobody");
  await output("send-key", "-s", "nest", "-b", room, "enter");
  await expect(output("block", "call", "-s", "nest", "-b", room, "open")).rejects.toThrow("Only a person");
  await Bun.sleep(500); // send-key returns before the room has done anything.
  const run = await saved();
  expect(run.questions.q1.status).toBe("open");
  expect(run.tasks["eggs-2"].gateCleared).toBeFalsy();
  expect(await Bun.file(join(server.dir, "xdg/rex/crex/owner.jsonl")).exists()).toBe(false);
}, 10_000);

test("an answer you moved away from isn't sent", async () => {
  await app.press(room, "digit_2", "2");
  await app.press(room, "key_j", "j");
  await app.press(room, "key_k", "k");
  await app.press(room, "enter");
  await screenWith("Your answer");
  await app.press(room, "escape");
  expect((await saved()).questions.q1.status).toBe("open");
}, 10_000);

test("the owner answers a question and allows a gate from the app", async () => {
  await app.press(room, "digit_1", "1");
  await screenWith("Enter sends answer 1: The owner");
  await app.press(room, "enter");
  const run = await savedWith(run => run.questions.q1.status === "answered");
  expect(run.questions.q1.answer).toBe("The owner");

  await screenWith("› ! GO? Leave the old nest");
  await app.press(room, "enter");
  await screenWith("Type GO for eggs-2");
  await app.press(room, "key_g", "g");
  await app.press(room, "key_o", "o");
  await app.press(room, "enter");
  await savedWith(run => run.tasks["eggs-2"].gateCleared);
  const said = (await Bun.file(join(server.dir, "xdg/rex/crex/owner.jsonl")).text()).trim().split("\n").map(line => JSON.parse(line));
  expect(said.map(({ id, text }) => [id, text])).toEqual([["q1", "The owner"], ["eggs-2", "GO"]]);
}, 10_000);

test("p asks the app to go to a worker's pane", async () => {
  await merge("Eggs", { tasks: { "eggs-1": { status: "doing" } } });
  for (let i = 0; i < 10 && !/›.*Carry the eggs/.test(await output("capture", "-s", "nest", "-b", room)); i++) await app.press(room, "key_j", "j");
  await screenWith("Its pane is blocked.");
  await app.press(room, "key_p", "p");
  expect((await app.asked).action).toBe("session.select");
}, 10_000);
