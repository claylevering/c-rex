import { afterAll, beforeAll, expect, test } from "bun:test";
import { mkdtemp, rm } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";

// A throwaway Rex server, so tests never see or touch your own sessions.
const env: Record<string, string | undefined> = { ...process.env };
for (const key of ["REX_BLOCK", "REX_CLIENT", "REX_SERVER", "REX_SESSION", "REX_CONFIG"]) delete env[key];

let dir: string;
let server: Bun.Subprocess;

function rex(...args: string[]): Bun.Subprocess<"ignore", "pipe", "pipe"> {
  return Bun.spawn(["rex", "--autostart=false", `--server=unix://${dir}/rex.sock`, ...args], { env, stderr: "pipe" });
}

beforeAll(async () => {
  dir = await mkdtemp(join(tmpdir(), "crex-"));
  env.HOME = dir; // The pet looks for agent logs here.
  await Bun.write(join(dir, "init.lua"), "");
  server = Bun.spawn(
    ["rex", "server", "run", "--listen", `unix://${dir}/rex.sock`, "--config", join(dir, "init.lua"),
      "--state-dir", join(dir, "state"), "--restore=false"],
    { env, stdout: "ignore", stderr: "ignore" },
  );
  for (let i = 0; i < 100; i++) {
    if ((await rex("ls").exited) === 0) return;
    await Bun.sleep(50);
  }
  throw new Error("the test Rex server did not start");
});

afterAll(async () => {
  server.kill();
  await server.exited;
  await rm(dir, { recursive: true });
});

test("the pet sleeps until a program needs you", async () => {
  await rex("new", "quiet", "--shell=none", "--", "sleep", "60").exited;
  const pet = rex("do", join(import.meta.dir, "../rex/pet/pet.lua"), "--all", "--for", "5s");
  await Bun.sleep(2000);

  const msg = Buffer.from("Deploy?").toString("base64");
  const report = `printf '\\033]7501;state=blocked:kind=permission:msg=${msg}\\033\\\\'; exec sleep 60`;
  await rex("new", "needy", "--shell=none", "--", "sh", "-c", report).exited;

  const screen = await pet.stdout.text();
  const asleep = screen.indexOf("all quiet");
  const awake = screen.indexOf("1 waiting on you");
  expect(asleep).toBeGreaterThan(-1);
  expect(awake).toBeGreaterThan(asleep);
  expect(screen).toContain("needy: Deploy?");
  expect(screen).not.toContain("tokens");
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
    join(dir, ".claude/projects/fake/session.jsonl"),
    claude("msg_old", yesterday, 5_000_000).repeat(10_000) + reply + '{"usage":{"output_tokens":oops\n' + reply,
  );

  const usage = { input_tokens: 900_000, cached_input_tokens: 600_000, output_tokens: 100_000, total_tokens: 1_000_000 };
  const report = JSON.stringify({
    type: "event_msg", timestamp: now.toISOString(),
    payload: { type: "token_count", info: { total_token_usage: usage, last_token_usage: usage } },
  }) + "\n";
  await Bun.write(join(dir, ".codex/sessions/fake.jsonl"), report + report);

  const screen = await rex("do", join(import.meta.dir, "../rex/pet/pet.lua"), "--all", "--for", "4s").stdout.text();
  expect(screen).toContain("ate 2 lawyers, 2.0M tokens");
  expect(screen).toContain("BUUURP!");
}, 15_000);
