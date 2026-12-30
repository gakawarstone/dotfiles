// New worktrees without a dialog: the branch and its folder are named after the
// repository (dotfiles-1, dotfiles-2, ...), then opened as a space with a terminal.
// This runs in the tab bar because a menu's own tasks stop when it closes.

import { appHome, exec, home, notify, panes, readTextFile, run, spaces } from "herdr";

async function git(cwd, args, on, timeout) {
  const r = await exec("git", args, { cwd, on, ...(timeout ? { timeout } : {}) });
  return { ok: r.code === 0, out: (r.stdout ?? "").trim(), err: (r.stderr || r.stdout || "").trim() };
}

async function must(...args) {
  const r = await git(...args);
  if (!r.ok) throw new Error(r.err || `git ${args[1][0]} failed.`);
  return r.out;
}

// The same setting Herdr's own worktree dialog uses.
async function root(on) {
  const raw = await readTextFile(`${appHome()}/settings.json`);
  const directory = (raw === null ? {} : JSON.parse(raw))?.worktrees?.directory ?? "~/.herdr/worktrees";
  if (!directory.startsWith("~/")) return directory.replace(/\/+$/, "");
  const userHome = on ? (await exec("sh", ["-c", 'printf %s "$HOME"'], { on })).stdout.trim() : home();
  if (!userHome) throw new Error("Could not find the home folder.");
  return `${userHome}${directory.slice(1)}`.replace(/\/+$/, "");
}

// The active space starts from its focused terminal, any other from its first one.
function folderOf(space) {
  const tabs = new Set(space.tabs.map(tab => tab.id));
  const own = panes().filter(p => tabs.has(p.tab) && p.cwd);
  return (own.find(p => space.active && p.focused) ?? own[0])?.cwd ?? space.folder;
}

export async function newWorktree(id) {
  try {
    const space = spaces().find(s => s.id === id);
    if (!space) return;
    const on = space.machine ?? undefined;
    const top = await must(folderOf(space), ["rev-parse", "--show-toplevel"], on);
    const common = await must(top, ["rev-parse", "--path-format=absolute", "--git-common-dir"], on);
    const parts = common.replace(/\/\.(git|bare)$/, "").split("/");
    const repo = parts.at(-1);
    const name = repo.replace(/[^\p{L}\p{M}\p{N}._-]+/gu, "-").replace(/^[-.]+|[-.]+$/g, "") || "worktree";

    const branches = (await must(top, ["for-each-ref", "--format=%(refname:short)", "refs/heads"], on)).split("\n");
    const used = branches.filter(b => b.startsWith(`${name}-`)).map(b => b.slice(name.length + 1))
      .filter(n => /^\d{1,6}$/.test(n)).map(Number);
    const branch = `${name}-${Math.max(0, ...used) + 1}`;
    const path = `${await root(on)}/${repo}/${branch}`;
    await must(top, ["worktree", "add", "-b", branch, path, "HEAD"], on, 600_000);
    run("space.new", { folder: path, machine: on ?? "" });
  } catch (error) {
    notify({ title: "Could not create a worktree", body: String(error?.message ?? error), level: "error" });
  }
}
