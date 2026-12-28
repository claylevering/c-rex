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

function report(state: string, msg: string): string {
  const encoded = Buffer.from(msg).toString("base64");
  return `printf '\\033]7501;state=${state}:msg=${encoded}\\033\\\\'; exec sleep 60`;
}

test("the pet sleeps until a program needs you", async () => {
  await rex("new", "quiet", "--shell=none", "--", "sleep", "60").exited;
  const pet = rex("do", join(import.meta.dir, "../rex/pet/pet.lua"), "--all", "--for", "5s");
  await Bun.sleep(2000);

  await rex("new", "needy", "--shell=none", "--", "sh", "-c", report("blocked", "Deploy?")).exited;

  const screen = await pet.stdout.text();
  const asleep = screen.indexOf("all quiet");
  const awake = screen.indexOf("1 waiting on you");
  expect(asleep).toBeGreaterThan(-1);
  expect(awake).toBeGreaterThan(asleep);
  expect(screen).toContain("needy: Deploy?");
}, 15_000);

test("the pet dances while anything works, even with finished work waiting", async () => {
  await rex("kill", "needy").exited;
  await rex("new", "finished", "--shell=none", "--", "sh", "-c", report("done", "Shipped")).exited;
  await rex("new", "busy", "--shell=none", "--", "sh", "-c", report("working", "Building")).exited;

  const pet = rex("do", join(import.meta.dir, "../rex/pet/pet.lua"), "--all", "--for", "3s");
  const frames = (await pet.stdout.text()).split("\x1b[H").slice(1);
  expect(frames.at(-1)).toContain("1 done, go look! · 1 working");
  expect(frames.at(-1)).not.toBe(frames.at(-2));
}, 15_000);
