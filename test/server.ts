import { mkdtemp, rm } from "node:fs/promises";
import { join } from "node:path";

export interface TestRex {
  dir: string;
  rex(...args: string[]): Bun.Subprocess<"ignore", "pipe", "pipe">;
  stop(): Promise<void>;
}

// A throwaway Rex server with its own home folder, so tests never see or touch your own sessions.
export async function startRex(config = ""): Promise<TestRex> {
  // Not tmpdir(): on macOS its path is too long for the sockets Rex makes for plugins.
  const dir = await mkdtemp("/tmp/crex-");
  const env: Record<string, string | undefined> = { ...process.env, HOME: dir, XDG_STATE_HOME: join(dir, "xdg") };
  for (const key of ["REX_BLOCK", "REX_CLIENT", "REX_SERVER", "REX_SESSION", "REX_CONFIG"]) delete env[key];
  const address = `unix://${dir}/rex.sock`;

  function rex(...args: string[]): Bun.Subprocess<"ignore", "pipe", "pipe"> {
    return Bun.spawn(["rex", "--autostart=false", `--server=${address}`, ...args], { env, stderr: "pipe" });
  }

  await Bun.write(join(dir, "init.lua"), config);
  const server = Bun.spawn(
    ["rex", "server", "run", "--listen", address, "--config", join(dir, "init.lua"),
      "--state-dir", join(dir, "state"), "--restore=false"],
    { env, stdout: "ignore", stderr: "ignore" },
  );
  async function stop(): Promise<void> {
    server.kill();
    await server.exited;
    await rm(dir, { recursive: true });
  }

  for (let i = 0; i < 100; i++) {
    if ((await rex("ls").exited) === 0) return { dir, rex, stop };
    await Bun.sleep(50);
  }
  await stop();
  throw new Error("the test Rex server did not start");
}

// A shell command that reports a program status.
export function status(state: string, msg: string): string {
  const encoded = Buffer.from(msg).toString("base64");
  return `printf '\\033]7501;state=${state}:msg=${encoded}\\033\\\\'`;
}

// A shell command that reports a program status, then waits.
export function report(state: string, msg: string): string {
  return `${status(state, msg)}; exec sleep 60`;
}
