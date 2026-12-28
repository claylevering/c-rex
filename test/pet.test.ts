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
}, 15_000);
