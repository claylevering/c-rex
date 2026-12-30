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
    { env, stdout: "ignore", stderr: Bun.file(join(dir, "rex.log")) },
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

interface Asked {
  action: string;
  args: Record<string, string>;
}

export interface TestApp {
  asked: Promise<Asked>; // The first thing a panel asks the app to do.
  press(block: string, key: string, text?: string): Promise<void>;
  close(): void;
}

// Connects the way the Rex app does, so a key press counts as a person's. It agrees to everything a panel asks it to do.
export async function openApp(server: TestRex, session: string): Promise<TestApp> {
  const socket = new WebSocket(`ws+unix://${server.dir}/rex.sock:/api/control`, { protocols: ["rex.control.v1"] });
  const replies = new Map<string, (message: any) => void>();
  const asked = Promise.withResolvers<Asked>();

  function send(message: object): void {
    socket.send(JSON.stringify(message));
  }
  function reply(id: string): Promise<any> {
    return new Promise(resolve => replies.set(id, resolve));
  }
  async function call(method: string, payload: object): Promise<void> {
    const id = crypto.randomUUID();
    send({ type: "request", id, method, payload });
    const { error } = await reply(id);
    if (error) throw new Error(`${method}: ${error.message}`);
  }

  socket.onmessage = event => {
    const message = JSON.parse(event.data);
    if (message.type !== "event") return replies.get(message.id ?? message.type)?.(message);
    if (message.payload.type !== "client_perform_requested") return;
    const { call_id, action, args } = message.payload.payload;
    asked.resolve({ action, args });
    void call("client.reply", { call_id, result: null });
  };
  await new Promise((resolve, reject) => {
    socket.onopen = resolve;
    socket.onerror = reject;
  });
  send({ type: "hello", client: { kind: "app", platform: "macos", name: "Test app", version: "1.0.0" }, api_revision: 69 });
  await reply("welcome");
  await call("session.attach", { session_id: session });

  async function press(block: string, key: string, text = ""): Promise<void> {
    await call("client.key", { session_id: session, block_id: block, key: { key, text, action: "press" } });
  }
  return { asked: asked.promise, press, close: () => socket.close() };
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
