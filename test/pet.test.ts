import { afterAll, beforeAll, expect, test } from "bun:test";
import { dirname, join } from "node:path";
import { report, startRex, type TestRex } from "./server";

const PET = join(import.meta.dir, "../rex/lua/crex/pet.lua");
let server: TestRex;

beforeAll(async () => {
  server = await startRex();
});
afterAll(() => server.stop());

test("the pet sleeps until a program needs you", async () => {
  await server.rex("new", "quiet", "--shell=none", "--", "sleep", "60").exited;
  // Rex can drop an event, so a pet that never hears one has to wake up too.
  const deaf = join(server.dir, "deaf.lua");
  await Bun.write(deaf, `
    package.path = "${dirname(PET)}/?.lua;" .. package.path
    local on = rex.on
    rex.on = function(event) on(event, function() end) end
    dofile("${PET}")
  `);
  const pets = [PET, deaf].map((script) => server.rex("do", script, "--all", "--for", "5s"));
  await Bun.sleep(2000);

  await server.rex("new", "needy", "--shell=none", "--", "sh", "-c", report("blocked", "Deploy?")).exited;

  for (const pet of pets) {
    const screen = await pet.stdout.text();
    const asleep = screen.indexOf("all quiet");
    const awake = screen.indexOf("1 waiting on you");
    expect(asleep).toBeGreaterThan(-1);
    expect(awake).toBeGreaterThan(asleep);
    expect(screen).toContain("needy: Deploy?");
    expect(screen).not.toContain("tokens");
  }
}, 15_000);

test("the pet eats each of today's tokens once", async () => {
  const claude = (id: string, time: Date, output_tokens: number) => JSON.stringify({
    type: "assistant", timestamp: time.toISOString(),
    message: { id, usage: { input_tokens: 100_000, cache_creation_input_tokens: 500_000, cache_read_input_tokens: 9e9, output_tokens } },
  }) + "\n";
  const now = new Date();
  const yesterday = new Date(now.getTime() - 24 * 60 * 60 * 1000);
  const reply = claude("msg_new", now, 1_000_000);
  await Bun.write(
    join(server.dir, ".claude/projects/fake/session.jsonl"),
    claude("msg_old", yesterday, 5_000_000).repeat(10_000) + reply + '{"usage":{"output_tokens":oops\n' + reply,
  );

  const usage = { input_tokens: 900_000, cached_input_tokens: 600_000, output_tokens: 100_000, total_tokens: 1_000_000 };
  const tokenCount = JSON.stringify({
    type: "event_msg", timestamp: now.toISOString(),
    payload: { type: "token_count", info: { total_token_usage: usage, last_token_usage: usage } },
  }) + "\n";
  await Bun.write(join(server.dir, ".codex/sessions/fake.jsonl"), tokenCount + tokenCount);

  const screen = await server.rex("do", PET, "--all", "--for", "4s").stdout.text();
  expect(screen).toContain("ate 2 lawyers, 2.0M tokens");
  expect(screen).toContain("BUUURP!");
}, 15_000);

test("the pet dances while anything works, even with finished work waiting", async () => {
  await server.rex("kill", "needy").exited;
  await server.rex("new", "finished", "--shell=none", "--", "sh", "-c", report("done", "Shipped")).exited;
  await server.rex("new", "busy", "--shell=none", "--", "sh", "-c", report("working", "Building")).exited;

  const pet = server.rex("do", PET, "--all", "--for", "3s");
  const frames = (await pet.stdout.text()).split("\x1b[H").slice(1);
  expect(frames.at(-1)).toContain("1 done, go look! · 1 working");
  expect(frames.at(-1)).not.toBe(frames.at(-2));
}, 15_000);
