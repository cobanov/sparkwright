#!/usr/bin/env node
// sparkwright: command-line front end. Every command prints human-readable text, or
// one JSON object with --json. Exit codes: 0 ok, 1 the effect has errors or the
// operation was rejected, 2 bad usage or environment.
import { readFileSync } from "node:fs";
import { parseArgs } from "node:util";
import * as api from "./index.ts";
import type { Diagnostic } from "./schema.ts";

const HELP = `sparkwright <command> [options]

Commands
  validate <file.vfx>                 schema check (no Godot needed)
  lint <file.vfx>                     schema + semantic lint through the addon compiler
  stats <file.vfx> [--series]         emitters, draw calls, particles, overdraw estimate
  render <file.vfx> [render options]  contact sheet, frames and metrics
  patch <file.vfx> --base-rev REV --ops '<json array>' | --ops-file F
  get <file.vfx> [--layers a,b]       print the effect with its revision
  migrate <file.vfx> [--write]        upgrade to the current format version
  catalog [texture|mesh|shader|archetype] [--query words]
  new <id> --archetype NAME [--dir DIR] [--params '<json>']
  pack --r R.png [--g G.png] [--b B.png] [--a A.png] --out OUT.png [--size N]
  svg-sdf <in.svg> --out OUT.png [--size 128] [--spread 16]
  decompose <id> <layer1.png> [layer2.png...] --out FILE.vfx
  export <file.vfx> --to <godot project> [--dry-run]
  schema <layer type|effect>          schema of one layer type
  daemon start|stop|status            long-running render process

Render options
  --camera three_quarter|top_down|side|gameplay_far   --background dark|mid|bright|checker_ground
  --pass rgb|grayscale|overdraw|alpha|diff
  --size WxH  --duration S  --out DIR  --frames  --params '<json>'  --solo LAYER  --mute a,b
  --position x,y,z  --move-to x,y,z  --yaw DEG  --compare-rev REV  --no-daemon

Global options
  --project DIR   Godot project with addons/sparkwright (default: nearest to the file)
  --json          machine-readable output
`;

const OPTIONS = {
  json: { type: "boolean" }, project: { type: "string" }, help: { type: "boolean", short: "h" },
  series: { type: "boolean" }, write: { type: "boolean" }, layers: { type: "string" },
  "base-rev": { type: "string" }, ops: { type: "string" }, "ops-file": { type: "string" }, "no-lint": { type: "boolean" },
  camera: { type: "string" }, background: { type: "string" }, pass: { type: "string" }, size: { type: "string" }, duration: { type: "string" },
  out: { type: "string" }, frames: { type: "boolean" }, params: { type: "string" }, solo: { type: "string" },
  mute: { type: "string" }, position: { type: "string" }, "move-to": { type: "string" }, yaw: { type: "string" },
  "compare-rev": { type: "string" }, "no-daemon": { type: "boolean" },
  query: { type: "string" }, archetype: { type: "string" }, dir: { type: "string" },
  to: { type: "string" }, "dry-run": { type: "boolean" }, port: { type: "string" },
  r: { type: "string" }, g: { type: "string" }, b: { type: "string" }, a: { type: "string" }, spread: { type: "string" },
} as const;

// parseArgs refuses "--position -2,0,0" (a value that starts with "-"), so join
// string options with their value first: "--position=-2,0,0".
const argv: string[] = [];
for (let i = 2; i < process.argv.length; i++) {
  const a = process.argv[i];
  const opt = (OPTIONS as Record<string, { type: string }>)[a.slice(2)];
  if (a.startsWith("--") && opt?.type === "string" && i + 1 < process.argv.length) argv.push(`${a}=${process.argv[++i]}`);
  else argv.push(a);
}

const { values: o, positionals: pos } = parseArgs({ args: argv, allowPositionals: true, options: OPTIONS });

function out(data: any, human: () => string): void {
  console.log(o.json ? JSON.stringify(data, null, 2) : human());
}

function fmtDiag(d: Diagnostic): string {
  const where = d.pointer ? ` ${d.pointer}` : "";
  return `${d.severity.padEnd(7)}${where}: ${d.message}${d.fix ? `\n         fix: ${d.fix}` : ""}`;
}

function diagText(ds: Diagnostic[], ok: boolean): string {
  const lines = ds.map(fmtDiag);
  lines.push(ok ? "ok" : "invalid");
  return lines.join("\n");
}

function need(n: number, usage: string): void {
  if (pos.length < n) {
    console.error(`usage: sparkwright ${usage}`);
    process.exit(2);
  }
}

function json(text: string | undefined, what: string): any {
  if (text === undefined) return undefined;
  try {
    return JSON.parse(text);
  } catch (e: any) {
    console.error(`${what} is not valid JSON: ${e.message}`);
    process.exit(2);
  }
}

async function main(): Promise<number> {
  const [cmd, ...args] = pos;
  if (!cmd || o.help) {
    console.log(HELP);
    return cmd ? 0 : 2;
  }
  const p = { project: o.project };
  switch (cmd) {
    case "validate": {
      need(2, "validate <file.vfx>");
      const r = api.validate(args[0]);
      out(r, () => diagText(r.diagnostics, r.ok));
      return r.ok ? 0 : 1;
    }
    case "lint": {
      need(2, "lint <file.vfx>");
      const r = await api.lint(args[0], p);
      out(r, () => diagText(r.diagnostics, r.ok));
      return r.ok ? 0 : 1;
    }
    case "stats": {
      need(2, "stats <file.vfx>");
      const r = await api.stats(args[0], { ...p, series: o.series });
      out(r, () => (r.ok ? Object.entries(r.stats).filter(([k]) => k !== "series").map(([k, v]) => `${k.padEnd(20)} ${JSON.stringify(v)}`).join("\n") : diagText(r.diagnostics, false)));
      return r.ok ? 0 : 1;
    }
    case "render": {
      need(2, "render <file.vfx> [options]");
      const r = await api.render(args[0], {
        ...p, out: o.out, camera: o.camera, background: o.background, pass: o.pass, size: o.size,
        duration: o.duration ? Number(o.duration) : undefined, frames: o.frames, params: json(o.params, "--params"),
        solo: o.solo, mute: o.mute?.split(","), position: o.position, move_to: o["move-to"],
        yaw: o.yaw ? Number(o.yaw) : undefined, compare_rev: o["compare-rev"], daemon: !o["no-daemon"],
      });
      out(r, () =>
        r.ok
          ? [`sheet  ${r.sheet}`, r.before_sheet ? `before ${r.before_sheet}` : "", r.compare_sheet ? `compare ${r.compare_sheet}` : "", `out    ${r.out}`, `time   ${r.ms} ms (${r.via})`,
             ...Object.entries(r.summary).map(([k, v]) => `${k.padEnd(22)} ${JSON.stringify(v)}`),
             ...(r.warnings ?? []).map((w: string) => `warning ${w}`)].filter(Boolean).join("\n")
          : r.error ?? diagText(r.diagnostics, false));
      return r.ok ? 0 : 1;
    }
    case "patch": {
      need(2, "patch <file.vfx> --base-rev REV --ops '<json>'");
      const ops = json(o["ops-file"] ? readFileSync(o["ops-file"], "utf8") : o.ops, "--ops");
      if (!o["base-rev"] || !ops) {
        console.error("patch needs --base-rev and --ops (or --ops-file)");
        return 2;
      }
      const r = await api.patch(args[0], o["base-rev"], ops, { ...p, lint: !o["no-lint"] });
      out(r, () => (r.ok ? `ok ${r.base_rev} -> ${r.rev}${r.diagnostics?.length ? "\n" + r.diagnostics.map(fmtDiag).join("\n") : ""}` : `${r.error}${r.diagnostics ? "\n" + r.diagnostics.map(fmtDiag).join("\n") : ""}`));
      return r.ok ? 0 : 1;
    }
    case "get": {
      need(2, "get <file.vfx>");
      const r = api.get(args[0], o.layers?.split(","));
      out(r, () => (r.ok ? `rev ${r.rev}\n${api.formatEffect(r.effect)}` : r.error));
      return r.ok ? 0 : 1;
    }
    case "migrate": {
      need(2, "migrate <file.vfx> [--write]");
      const r = await api.migrate(args[0], { ...p, write: o.write });
      out(r, () => (r.ok ? `format ${r.from} -> ${r.to}${r.changed ? (o.write ? " (written)" : " (use --write to save)") : " (already current)"}` : diagText(r.diagnostics, false)));
      return r.ok ? 0 : 1;
    }
    case "catalog": {
      const kind = args[0] as api.Kind | undefined;
      if (kind && !["texture", "mesh", "shader", "archetype"].includes(kind)) {
        console.error("kind must be texture, mesh, shader or archetype");
        return 2;
      }
      const r = api.catalog(kind, o.query, o.project);
      out(r, () => r.map((e) => `${e.kind.padEnd(10)} ${e.ref.startsWith("/") ? e.id : e.ref.padEnd(24)}  ${e.description}`).join("\n"));
      return 0;
    }
    case "new": {
      need(2, "new <id> --archetype NAME [--dir DIR]");
      if (!o.archetype) {
        console.error("new needs --archetype (see: sparkwright catalog archetype)");
        return 2;
      }
      const r = api.create(args[0], o.archetype, o.dir ?? ".", json(o.params, "--params") ?? {}, p);
      out(r, () => (r.ok ? `created ${r.path} (rev ${r.rev})` : r.error));
      return r.ok ? 0 : 1;
    }
    case "pack": {
      if (!o.out) {
        console.error("usage: sparkwright pack --r R.png [--g G.png] [--b B.png] [--a A.png] --out OUT.png [--size N]");
        return 2;
      }
      const r = api.packChannels({
        r: o.r, g: o.g, b: o.b, a: o.a, out: o.out,
        size: o.size ? Number(o.size) : undefined,
      });
      out(r, () => `packed ${r.out} (${r.width}x${r.height})`);
      return 0;
    }
    case "svg-sdf": {
      need(2, "svg-sdf <in.svg> --out OUT.png [--size 128] [--spread 16]");
      if (!o.out) {
        console.error("svg-sdf needs --out OUT.png");
        return 2;
      }
      const r = api.svgToSdf({
        svgPath: args[0], out: o.out,
        size: o.size ? Number(o.size) : undefined,
        spread: o.spread ? Number(o.spread) : undefined,
      });
      out(r, () => `sdf ${r.out} (${r.size}x${r.size}, spread=${r.spread}, shapes=${r.shapes})`);
      return 0;
    }
    case "decompose": {
      need(3, "decompose <id> <layer1.png> [layer2.png...] --out FILE.vfx");
      if (!o.out) {
        console.error("decompose needs --out FILE.vfx");
        return 2;
      }
      const r = api.decomposeToVfx(args[0], args.slice(1), o.out, o.project);
      out(r, () => `created ${r.path} with ${r.layers.length} layers (${r.layers.join(", ")})`);
      return 0;
    }
    case "export": {
      need(2, "export <file.vfx> --to <project>");
      if (!o.to) {
        console.error("export needs --to <godot project dir>");
        return 2;
      }
      const r = api.exportEffect(args[0], o.to, { dry_run: o["dry-run"], dir: o.dir });
      out(r, () => (r.ok ? [...r.actions.map((a: string) => (r.dry_run ? "would " : "") + a), ...r.warnings.map((w: string) => "warning " + w)].join("\n") : r.error ?? diagText(r.diagnostics, false)));
      return r.ok ? 0 : 1;
    }
    case "schema": {
      need(2, "schema <particles|mesh|light|beam|trail|decal|shake|cue|effect>");
      const r = api.schemaFor(args[0]);
      out(r, () => (r.ok ? JSON.stringify({ schema: r.schema, $defs: r.$defs }, null, 2) : r.error));
      return r.ok ? 0 : 1;
    }
    case "daemon": {
      const port = o.port ? Number(o.port) : api.DAEMON_PORT;
      const sub = args[0];
      if (sub === "start") {
        const r = await api.startDaemon(api.findProject(o.project), port);
        out(r, () => `daemon running (pid ${r.pid}, ${r.driver}/${r.method}) on 127.0.0.1:${port}`);
        return 0;
      }
      if (sub === "stop") {
        const r = await api.stopDaemon(port);
        out({ stopped: r }, () => (r ? "daemon stopped" : "no daemon running"));
        return 0;
      }
      if (sub === "status") {
        const r = await api.daemonRequest({ id: 0, cmd: "ping" }, port, 2000).catch(() => undefined);
        out(r ?? { running: false }, () => (r ? `running pid ${r.pid} ${r.driver}/${r.method} ${r.godot}` : "not running"));
        return r ? 0 : 1;
      }
      console.error("usage: sparkwright daemon start|stop|status");
      return 2;
    }
    default:
      console.error(`unknown command '${cmd}'\n\n${HELP}`);
      return 2;
  }
}

main().then(
  (code) => process.exit(code),
  (e) => {
    console.error(o.json ? JSON.stringify({ ok: false, error: e.message }) : `error: ${e.message}`);
    process.exit(2);
  },
);
