// Running Godot: the headless compiler bridge, one-shot renders and the render daemon.
import { spawn } from "node:child_process";
import { randomBytes } from "node:crypto";
import { existsSync, readdirSync, readFileSync, rmSync, statSync, writeFileSync } from "node:fs";
import { createConnection, type Socket } from "node:net";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";
import { godotBinary } from "./paths.ts";

export const DAEMON_PORT = Number(process.env.SPARKWRIGHT_PORT || 47800);
const RENDER_SCENE = "res://addons/sparkwright/render/render_main.tscn";
const BRIDGE = "res://addons/sparkwright/tools/bridge.gd";

function tokenFile(port: number): string {
  return join(tmpdir(), `sparkwright-daemon-${port}.token`);
}

function readDaemonToken(port: number): string | undefined {
  if (process.env.SPARKWRIGHT_DAEMON_TOKEN) return process.env.SPARKWRIGHT_DAEMON_TOKEN;
  const f = tokenFile(port);
  return existsSync(f) ? readFileSync(f, "utf8").trim() || undefined : undefined;
}

export interface RunResult {
  code: number;
  stdout: string;
  stderr: string;
}

export function run(args: string[], opts: { timeoutMs?: number; doneMarker?: string } = {}): Promise<RunResult> {
  return new Promise((resolvePromise, reject) => {
    const child = spawn(godotBinary(), args, { stdio: ["ignore", "pipe", "pipe"] });
    let stdout = "";
    let stderr = "";
    let grace: NodeJS.Timeout | undefined;
    child.stdout.on("data", (d) => {
      stdout += d;
      // Godot occasionally hangs while exiting after its work is done (seen with
      // Metal on macOS). Once the result line is out, give it a moment, then stop it.
      if (opts.doneMarker && !grace && stdout.includes(opts.doneMarker)) {
        grace = setTimeout(() => child.kill("SIGKILL"), 3000);
      }
    });
    child.stderr.on("data", (d) => (stderr += d));
    const timer = setTimeout(() => child.kill("SIGKILL"), opts.timeoutMs ?? 120_000);
    child.on("error", (e: any) =>
      reject(
        new Error(
          e.code === "ENOENT"
            ? `Godot not found ('${godotBinary()}'); install Godot 4.7 or set SPARKWRIGHT_GODOT`
            : e.message,
        ),
      ),
    );
    child.on("close", (code) => {
      clearTimeout(timer);
      if (grace) clearTimeout(grace);
      resolvePromise({ code: code ?? -1, stdout, stderr });
    });
  });
}

function newestMtime(dir: string): number {
  let t = 0;
  for (const e of readdirSync(dir, { withFileTypes: true })) {
    const p = join(dir, e.name);
    if (e.isDirectory()) t = Math.max(t, newestMtime(p));
    else if (!e.name.endsWith(".import") && !e.name.endsWith(".uid")) t = Math.max(t, statSync(p).mtimeMs);
  }
  return t;
}

/**
 * Imports the project when needed: on first use (library textures) and after addon
 * scripts changed, so Godot's global class cache knows every class_name.
 */
export async function ensureImported(project: string): Promise<void> {
  // Godot rewrites neither the class cache nor anything else when an import finds
  // nothing new, so freshness is tracked with our own stamp file.
  const stamp = join(project, ".godot", "sparkwright_import.stamp");
  const fresh =
    existsSync(join(project, ".godot", "imported")) &&
    existsSync(stamp) &&
    statSync(stamp).mtimeMs >= newestMtime(join(project, "addons", "sparkwright"));
  if (fresh) return;
  await run(["--headless", "--path", project, "--import"], { timeoutMs: 300_000 });
  writeFileSync(stamp, new Date().toISOString() + "\n");
}

/** Runs a bridge command and returns its JSON result. */
export async function bridge(project: string, cmd: string, file: string, extra: string[] = []): Promise<any> {
  await ensureImported(project);
  const r = await run(["--headless", "--path", project, "-s", BRIDGE, "--", cmd, resolve(file), ...extra.map((x) => resolve(x))]);
  const line = r.stdout.split("\n").find((l) => l.startsWith("SPARKWRIGHT_JSON "));
  if (!line) throw new Error(`Godot bridge produced no result (exit ${r.code}):\n${r.stderr || r.stdout}`);
  const out = JSON.parse(line.slice("SPARKWRIGHT_JSON ".length));
  if (out.error) throw new Error(out.error);
  return out;
}

/** One-shot render in a new Godot process (needs a display; not --headless). */
export async function renderOnce(project: string, job: Record<string, unknown>): Promise<any> {
  await ensureImported(project);
  const args = ["--path", project, "--fixed-fps", "60", "--resolution", "320x180", RENDER_SCENE, "--"];
  for (const [k, v] of Object.entries(job)) {
    if (v === undefined || v === null) continue;
    args.push(`--${k}`, typeof v === "object" ? JSON.stringify(v) : String(v));
  }
  const r = await run(args, { doneMarker: "SPARKWRIGHT_RESULT " });
  const jsonLine = r.stdout.split("\n").find((l) => l.startsWith("SPARKWRIGHT_RESULT_JSON "));
  let resultPath: string | undefined;
  if (jsonLine) {
    resultPath = JSON.parse(jsonLine.slice("SPARKWRIGHT_RESULT_JSON ".length)).result_json;
  } else {
    const line = r.stdout.split("\n").find((l) => l.startsWith("SPARKWRIGHT_RESULT "));
    if (line) {
      const m = /^SPARKWRIGHT_RESULT (.+?)(?: ms_total=|$)/.exec(line);
      resultPath = m?.[1];
    }
  }
  if (!resultPath) throw new Error(`render failed (exit ${r.code}):\n${r.stderr.slice(-2000)}`);
  return JSON.parse(readFileSync(resultPath, "utf8"));
}

/** Sends one request to a running daemon. Resolves undefined if none is listening. */
export function daemonRequest(req: Record<string, unknown>, port = DAEMON_PORT, timeoutMs = 120_000): Promise<any | undefined> {
  return new Promise((resolvePromise, reject) => {
    const sock: Socket = createConnection({ host: "127.0.0.1", port });
    let buf = "";
    let done = false;
    const timer = setTimeout(() => {
      if (!done) {
        done = true;
        sock.destroy();
        reject(new Error("render daemon timed out"));
      }
    }, timeoutMs);
    const token = readDaemonToken(port);
    const payload = token && req.token === undefined ? { ...req, token } : req;
    sock.on("connect", () => sock.write(JSON.stringify(payload) + "\n"));
    sock.on("data", (d) => {
      buf += d;
      const nl = buf.indexOf("\n");
      if (nl >= 0 && !done) {
        done = true;
        clearTimeout(timer);
        sock.end();
        resolvePromise(JSON.parse(buf.slice(0, nl)).result);
      }
    });
    sock.on("error", (e: any) => {
      clearTimeout(timer);
      if (done) return;
      done = true;
      if (e.code === "ECONNREFUSED") resolvePromise(undefined);
      else reject(e);
    });
  });
}

/** Starts a detached daemon for `project` and waits until it answers ping. */
export async function startDaemon(project: string, port = DAEMON_PORT): Promise<any> {
  const existing = await daemonRequest({ id: 0, cmd: "ping" }, port, 2000).catch(() => undefined);
  if (existing) return existing;
  await ensureImported(project);
  const token = process.env.SPARKWRIGHT_DAEMON_TOKEN || randomBytes(24).toString("hex");
  writeFileSync(tokenFile(port), token + "\n", { mode: 0o600 });
  const child = spawn(
    godotBinary(),
    ["--path", project, "--fixed-fps", "60", "--resolution", "320x180", RENDER_SCENE, "--", "--serve", String(port)],
    { detached: true, stdio: "ignore", env: { ...process.env, SPARKWRIGHT_DAEMON_TOKEN: token } },
  );
  child.unref();
  for (let i = 0; i < 100; i++) {
    await new Promise((r) => setTimeout(r, 100));
    const pong = await daemonRequest({ id: 0, cmd: "ping", token }, port, 2000).catch(() => undefined);
    if (pong) return pong;
  }
  throw new Error("render daemon did not start within 10 s");
}

export async function stopDaemon(port = DAEMON_PORT): Promise<boolean> {
  const r = await daemonRequest({ id: 0, cmd: "quit" }, port, 5000).catch(() => undefined);
  rmSync(tokenFile(port), { force: true });
  return r !== undefined;
}
