import { afterEach, describe, expect, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { createHash } from "node:crypto";
import {
  chmodSync,
  existsSync,
  mkdirSync,
  mkdtempSync,
  readFileSync,
  realpathSync,
  rmSync,
  symlinkSync,
  writeFileSync,
} from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";

const tempDirs: string[] = [];

afterEach(() => {
  for (const dir of tempDirs.splice(0)) {
    rmSync(dir, { force: true, recursive: true });
  }
});

function makeTempDir(prefix: string) {
  const dir = mkdtempSync(join(tmpdir(), prefix));
  tempDirs.push(dir);
  return dir;
}

function writeExecutable(filePath: string, contents: string) {
  writeFileSync(filePath, contents);
  chmodSync(filePath, 0o755);
}

function copyRepoScript(relativePath: string, destinationRoot: string) {
  const destination = join(destinationRoot, relativePath);
  mkdirSync(dirname(destination), { recursive: true });
  writeFileSync(
    destination,
    readFileSync(join(process.cwd(), relativePath), "utf8")
  );
  chmodSync(destination, 0o755);
}

function runGit(repo: string, args: string[]) {
  const result = spawnSync("git", args, {
    cwd: repo,
    encoding: "utf8",
    stdio: "pipe",
  });
  if (result.status !== 0) {
    throw new Error(
      `git ${args.join(" ")} failed: ${result.stderr || result.stdout || "unknown error"}`
    );
  }
}

describe("bin/bootstrap-worktree", () => {
  test("copies env files and runs bootstrap commands for a fresh worktree", () => {
    const sandbox = makeTempDir("worktree-bootstrap-");
    const mainWorktree = join(sandbox, "main");
    const worktree = join(sandbox, "worktree");
    const fakeBin = join(sandbox, "bin");
    const logFile = join(sandbox, "commands.log");

    mkdirSync(join(mainWorktree, "apps", "tools-web"), { recursive: true });
    mkdirSync(join(mainWorktree, "apps", "platform"), { recursive: true });
    mkdirSync(join(worktree, "apps", "tools-web"), { recursive: true });
    mkdirSync(join(worktree, "apps", "platform"), { recursive: true });
    mkdirSync(fakeBin, { recursive: true });

    writeFileSync(
      join(mainWorktree, "apps", "tools-web", ".env.local"),
      "LOCAL_ONLY=1\n"
    );
    writeFileSync(
      join(worktree, "apps", "platform", "Gemfile.lock"),
      "GEM\n  specs:\n\nPLATFORMS\n  ruby\n\nDEPENDENCIES\n"
    );
    writeFileSync(join(worktree, ".mise.toml"), "[tools]\nbun = '1.3.10'\n");

    writeExecutable(
      join(fakeBin, "bun"),
      `#!/usr/bin/env bash
printf 'bun %s\n' "$*" >> "${logFile}"
`
    );
    writeExecutable(
      join(fakeBin, "mise"),
      `#!/usr/bin/env bash
printf 'mise %s\n' "$*" >> "${logFile}"
`
    );
    writeExecutable(
      join(fakeBin, "bundle"),
      `#!/usr/bin/env bash
printf 'bundle %s\n' "$*" >> "${logFile}"
if [ "$1" = "check" ]; then
  exit 1
fi
`
    );

    const result = spawnSync(
      "bash",
      ["bin/bootstrap-worktree", mainWorktree, worktree],
      {
        cwd: process.cwd(),
        env: {
          ...process.env,
          PATH: `${fakeBin}:${process.env.PATH ?? ""}`,
        },
        encoding: "utf8",
      }
    );

    expect(result.status).toBe(0);
    expect(
      readFileSync(join(worktree, "apps", "tools-web", ".env.local"), "utf8")
    ).toBe("LOCAL_ONLY=1\n");

    const log = readFileSync(logFile, "utf8");
    expect(log).toContain(`mise trust ${join(worktree, ".mise.toml")}`);
    expect(log).toContain("bun install");
    expect(log).toContain("mise exec -- bundle install");
  });

  test("reruns bun install when the lockfile hash changes in an existing worktree", () => {
    const sandbox = makeTempDir("worktree-bootstrap-lock-");
    const mainWorktree = join(sandbox, "main");
    const worktree = join(sandbox, "worktree");
    const fakeBin = join(sandbox, "bin");
    const logFile = join(sandbox, "commands.log");

    mkdirSync(join(mainWorktree, "apps"), { recursive: true });
    mkdirSync(join(worktree, ".worktree-state"), { recursive: true });
    mkdirSync(join(worktree, "node_modules"), { recursive: true });
    mkdirSync(fakeBin, { recursive: true });

    writeFileSync(join(worktree, "bun.lock"), "lock-v2\n");
    writeFileSync(
      join(worktree, ".worktree-state", "bun.lock.hash"),
      "stale-hash\n"
    );

    writeExecutable(
      join(fakeBin, "bun"),
      `#!/usr/bin/env bash
printf 'bun %s\n' "$*" >> "${logFile}"
`
    );

    const result = spawnSync(
      "bash",
      ["bin/bootstrap-worktree", mainWorktree, worktree],
      {
        cwd: process.cwd(),
        env: {
          ...process.env,
          PATH: `${fakeBin}:${process.env.PATH ?? ""}`,
        },
        encoding: "utf8",
      }
    );

    expect(result.status).toBe(0);
    expect(readFileSync(logFile, "utf8")).toContain("bun install");
    expect(
      readFileSync(join(worktree, ".worktree-state", "bun.lock.hash"), "utf8")
    ).not.toBe("stale-hash\n");
  });

  test("reruns platform bundle install when bundle check fails in an existing worktree", () => {
    const sandbox = makeTempDir("worktree-bootstrap-platform-lock-");
    const mainWorktree = join(sandbox, "main");
    const worktree = join(sandbox, "worktree");
    const fakeBin = join(sandbox, "bin");
    const logFile = join(sandbox, "commands.log");
    const gemfileLock = "GEM\n  specs:\n\nPLATFORMS\n  ruby\n\nDEPENDENCIES\n";

    mkdirSync(join(mainWorktree, "apps"), { recursive: true });
    mkdirSync(join(worktree, ".worktree-state"), { recursive: true });
    mkdirSync(join(worktree, "apps", "platform"), { recursive: true });
    mkdirSync(join(worktree, "node_modules"), { recursive: true });
    mkdirSync(fakeBin, { recursive: true });

    writeFileSync(
      join(worktree, "apps", "platform", "Gemfile.lock"),
      gemfileLock
    );
    writeFileSync(
      join(worktree, ".worktree-state", "apps.platform.Gemfile.lock.hash"),
      `${
        spawnSync(
          "shasum",
          ["-a", "256", join(worktree, "apps", "platform", "Gemfile.lock")],
          {
            encoding: "utf8",
          }
        ).stdout.split(" ")[0]
      }\n`
    );

    writeExecutable(
      join(fakeBin, "mise"),
      `#!/usr/bin/env bash
printf 'mise %s\n' "$*" >> "${logFile}"
if [ "$1" = "exec" ]; then
  shift
fi
if [ "$1" = "--" ]; then
  shift
fi
exec "$@"
`
    );
    writeExecutable(
      join(fakeBin, "bundle"),
      `#!/usr/bin/env bash
printf 'bundle %s\n' "$*" >> "${logFile}"
if [ "$1" = "check" ]; then
  exit 1
fi
`
    );

    const result = spawnSync(
      "bash",
      ["bin/bootstrap-worktree", mainWorktree, worktree],
      {
        cwd: process.cwd(),
        env: {
          ...process.env,
          PATH: `${fakeBin}:${process.env.PATH ?? ""}`,
        },
        encoding: "utf8",
      }
    );

    expect(result.status).toBe(0);
    const log = readFileSync(logFile, "utf8");
    expect(log).toContain("mise exec -- bundle check");
    expect(log).toContain("mise exec -- bundle install");
  });

  test("reruns doppler setup when the configured project matches but config differs", () => {
    const sandbox = makeTempDir("worktree-bootstrap-doppler-");
    const mainWorktree = join(sandbox, "main");
    const worktree = join(sandbox, "worktree");
    const fakeBin = join(sandbox, "bin");
    const logFile = join(sandbox, "commands.log");

    mkdirSync(join(mainWorktree, "apps"), { recursive: true });
    mkdirSync(join(worktree, "apps", "cms"), { recursive: true });
    mkdirSync(join(worktree, "node_modules"), { recursive: true });
    mkdirSync(join(worktree, ".worktree-state"), { recursive: true });
    mkdirSync(fakeBin, { recursive: true });

    writeFileSync(
      join(worktree, "apps", "cms", "doppler.yaml"),
      "setup:\n  project: cms\n  config: dev\n"
    );
    writeFileSync(join(worktree, "bun.lock"), "lock-v1\n");
    writeFileSync(
      join(worktree, ".worktree-state", "bun.lock.hash"),
      `${createHash("sha256").update("lock-v1\n").digest("hex")}\n`
    );

    writeExecutable(
      join(fakeBin, "doppler"),
      `#!/usr/bin/env bash
printf 'doppler %s\n' "$*" >> "${logFile}"
if [ "$1" = "configure" ] && [ "$2" = "get" ] && [ "$3" = "project" ]; then
  printf 'cms\n'
  exit 0
fi
if [ "$1" = "configure" ] && [ "$2" = "get" ] && [ "$3" = "config" ]; then
  printf 'staging\n'
  exit 0
fi
if [ "$1" = "setup" ] && [ "$2" = "--no-interactive" ]; then
  exit 0
fi
exit 1
`
    );

    const result = spawnSync(
      "bash",
      ["bin/bootstrap-worktree", mainWorktree, worktree],
      {
        cwd: process.cwd(),
        env: {
          ...process.env,
          PATH: `${fakeBin}:${process.env.PATH ?? ""}`,
        },
        encoding: "utf8",
      }
    );

    expect(result.status).toBe(0);
    expect(readFileSync(logFile, "utf8")).toContain(
      "doppler setup --no-interactive"
    );
    expect(result.stdout).toContain("Setting up doppler for apps/cms...");
  });

  test("creates detached agent worktrees inside repo .worktrees and bootstraps them", () => {
    const sandbox = makeTempDir("agent-worktree-");
    const repo = join(sandbox, "repo");
    const fakeBin = join(sandbox, "bin");
    const logFile = join(sandbox, "commands.log");

    mkdirSync(join(repo, "apps", "tools-web"), { recursive: true });
    mkdirSync(join(repo, "bin"), { recursive: true });
    mkdirSync(fakeBin, { recursive: true });

    copyRepoScript("bin/bootstrap-worktree", repo);
    copyRepoScript("bin/create-agent-worktree", repo);

    writeFileSync(
      join(repo, "apps", "tools-web", ".env.local"),
      "API_URL=https://api.example.com\n"
    );
    writeFileSync(join(repo, "bun.lock"), "lock-v1\n");

    runGit(repo, ["init"]);
    runGit(repo, ["config", "user.email", "tests@example.com"]);
    runGit(repo, ["config", "user.name", "Test Runner"]);
    runGit(repo, ["add", "."]);
    runGit(repo, ["commit", "-m", "init"]);

    writeExecutable(
      join(fakeBin, "bun"),
      `#!/usr/bin/env bash
printf 'bun %s\n' "$*" >> "${logFile}"
`
    );

    const result = spawnSync(
      "bash",
      ["bin/create-agent-worktree", "agent-session"],
      {
        cwd: repo,
        env: {
          ...process.env,
          PATH: `${fakeBin}:${process.env.PATH ?? ""}`,
        },
        encoding: "utf8",
      }
    );

    expect(result.status).toBe(0);

    const worktreePath = join(repo, ".worktrees", "agent-session");
    expect(result.stdout.trim()).toBe(realpathSync(worktreePath));
    expect(
      readFileSync(
        join(worktreePath, "apps", "tools-web", ".env.local"),
        "utf8"
      )
    ).toBe("API_URL=https://api.example.com\n");
    expect(
      spawnSync("git", ["symbolic-ref", "-q", "HEAD"], {
        cwd: worktreePath,
        stdio: ["ignore", "pipe", "ignore"],
      }).status
    ).not.toBe(0);
    expect(readFileSync(logFile, "utf8")).toContain("bun install");

    const nestedResult = spawnSync(
      "bash",
      ["bin/create-agent-worktree", "nested-session"],
      {
        cwd: worktreePath,
        env: {
          ...process.env,
          PATH: `${fakeBin}:${process.env.PATH ?? ""}`,
        },
        encoding: "utf8",
      }
    );

    expect(nestedResult.status).toBe(0);
    expect(nestedResult.stdout.trim()).toBe(
      realpathSync(join(repo, ".worktrees", "nested-session"))
    );
  });

  test("creates agent worktrees under the real repo root when invoked via a symlink", () => {
    const sandbox = makeTempDir("agent-worktree-symlink-");
    const repo = join(sandbox, "repo");
    const repoLink = join(sandbox, "repo-link");
    const fakeBin = join(sandbox, "bin");
    const logFile = join(sandbox, "commands.log");

    mkdirSync(join(repo, "apps", "tools-web"), { recursive: true });
    mkdirSync(join(repo, "bin"), { recursive: true });
    mkdirSync(fakeBin, { recursive: true });

    copyRepoScript("bin/bootstrap-worktree", repo);
    copyRepoScript("bin/create-agent-worktree", repo);

    writeFileSync(
      join(repo, "apps", "tools-web", ".env.local"),
      "API_URL=https://api.example.com\n"
    );
    writeFileSync(join(repo, "bun.lock"), "lock-v1\n");

    runGit(repo, ["init"]);
    runGit(repo, ["config", "user.email", "tests@example.com"]);
    runGit(repo, ["config", "user.name", "Test Runner"]);
    runGit(repo, ["add", "."]);
    runGit(repo, ["commit", "-m", "init"]);

    symlinkSync(repo, repoLink);

    writeExecutable(
      join(fakeBin, "bun"),
      `#!/usr/bin/env bash
printf 'bun %s\n' "$*" >> "${logFile}"
`
    );

    const result = spawnSync(
      "bash",
      ["bin/create-agent-worktree", "agent-session"],
      {
        cwd: repoLink,
        env: {
          ...process.env,
          PATH: `${fakeBin}:${process.env.PATH ?? ""}`,
        },
        encoding: "utf8",
      }
    );

    expect(result.status).toBe(0);
    expect(result.stdout.trim()).toBe(
      realpathSync(join(repo, ".worktrees", "agent-session"))
    );
  });

  test("launches claude from the created worktree directory", () => {
    const sandbox = makeTempDir("claude-worktree-");
    const repo = join(sandbox, "repo");
    const fakeBin = join(sandbox, "bin");
    const logFile = join(sandbox, "claude.log");

    mkdirSync(join(repo, "bin"), { recursive: true });
    mkdirSync(join(repo, ".worktrees", "feature-123"), { recursive: true });
    mkdirSync(fakeBin, { recursive: true });

    copyRepoScript("bin/claude-worktree", repo);
    writeExecutable(
      join(repo, "bin", "worktree"),
      `#!/usr/bin/env bash
printf 'worktree %s\n' "$*" >> "${logFile}"
`
    );
    writeExecutable(
      join(fakeBin, "claude"),
      `#!/usr/bin/env bash
printf 'pwd=%s\n' "$PWD" >> "${logFile}"
printf 'args=%s\n' "$*" >> "${logFile}"
`
    );

    runGit(repo, ["init"]);

    const result = spawnSync("bash", ["bin/claude-worktree", "feature-123"], {
      cwd: repo,
      env: {
        ...process.env,
        PATH: `${fakeBin}:${process.env.PATH ?? ""}`,
      },
      encoding: "utf8",
    });

    expect(result.status).toBe(0);

    const log = readFileSync(logFile, "utf8");
    expect(log).toContain("worktree feature-123 main");
    expect(log).toContain(
      `pwd=${realpathSync(join(repo, ".worktrees", "feature-123"))}`
    );
    expect(log).toContain(`args=--add-dir ${realpathSync(repo)}`);
  });

  test("launches cursor in a new window for the created worktree", () => {
    const sandbox = makeTempDir("cursor-worktree-");
    const repo = join(sandbox, "repo");
    const fakeBin = join(sandbox, "bin");
    const logFile = join(sandbox, "cursor.log");

    mkdirSync(join(repo, "bin"), { recursive: true });
    mkdirSync(join(repo, ".worktrees", "feature-456"), { recursive: true });
    mkdirSync(fakeBin, { recursive: true });

    copyRepoScript("bin/cursor-worktree", repo);
    writeExecutable(
      join(repo, "bin", "worktree"),
      `#!/usr/bin/env bash
printf 'worktree %s\n' "$*" >> "${logFile}"
`
    );
    writeExecutable(
      join(fakeBin, "cursor"),
      `#!/usr/bin/env bash
printf 'pwd=%s\n' "$PWD" >> "${logFile}"
printf 'args=%s\n' "$*" >> "${logFile}"
`
    );

    runGit(repo, ["init"]);

    const result = spawnSync("bash", ["bin/cursor-worktree", "feature-456"], {
      cwd: repo,
      env: {
        ...process.env,
        PATH: `${fakeBin}:${process.env.PATH ?? ""}`,
      },
      encoding: "utf8",
    });

    expect(result.status).toBe(0);

    const log = readFileSync(logFile, "utf8");
    expect(log).toContain("worktree feature-456 main");
    expect(log).toContain(
      `pwd=${realpathSync(join(repo, ".worktrees", "feature-456"))}`
    );
    expect(log).toContain(
      `args=-n ${realpathSync(join(repo, ".worktrees", "feature-456"))}`
    );
  });

  test("launches codex with the created worktree directory", () => {
    const sandbox = makeTempDir("codex-worktree-");
    const repo = join(sandbox, "repo");
    const fakeBin = join(sandbox, "bin");
    const logFile = join(sandbox, "codex.log");

    mkdirSync(join(repo, "bin"), { recursive: true });
    mkdirSync(join(repo, ".worktrees", "feature-789"), { recursive: true });
    mkdirSync(fakeBin, { recursive: true });

    copyRepoScript("bin/codex-worktree", repo);
    writeExecutable(
      join(repo, "bin", "worktree"),
      `#!/usr/bin/env bash
printf 'worktree %s\n' "$*" >> "${logFile}"
`
    );
    writeExecutable(
      join(fakeBin, "codex"),
      `#!/usr/bin/env bash
printf 'pwd=%s\n' "$PWD" >> "${logFile}"
printf 'args=%s\n' "$*" >> "${logFile}"
`
    );

    runGit(repo, ["init"]);

    const result = spawnSync("bash", ["bin/codex-worktree", "feature-789"], {
      cwd: repo,
      env: {
        ...process.env,
        PATH: `${fakeBin}:${process.env.PATH ?? ""}`,
      },
      encoding: "utf8",
    });

    expect(result.status).toBe(0);

    const log = readFileSync(logFile, "utf8");
    expect(log).toContain("worktree feature-789 main");
    expect(log).toContain(`pwd=${realpathSync(repo)}`);
    expect(log).toContain(
      `args=--cd ${realpathSync(join(repo, ".worktrees", "feature-789"))}`
    );
  });

  test("rejects invalid agent worktree names", () => {
    const sandbox = makeTempDir("invalid-agent-worktree-");
    const repo = join(sandbox, "repo");

    mkdirSync(join(repo, "bin"), { recursive: true });

    copyRepoScript("bin/bootstrap-worktree", repo);
    copyRepoScript("bin/create-agent-worktree", repo);
    runGit(repo, ["init"]);

    const result = spawnSync("bash", ["bin/create-agent-worktree", "../oops"], {
      cwd: repo,
      encoding: "utf8",
    });

    expect(result.status).toBe(1);
    expect(result.stderr).toContain("Invalid worktree name");
  });

  test("refuses to remove paths outside repo worktrees", () => {
    const sandbox = makeTempDir("remove-agent-worktree-");
    const repo = join(sandbox, "repo");
    const outsidePath = join(sandbox, "outside-worktree");

    mkdirSync(join(repo, "bin"), { recursive: true });
    mkdirSync(outsidePath, { recursive: true });

    copyRepoScript("bin/remove-agent-worktree", repo);
    runGit(repo, ["init"]);

    const canonicalRepo = realpathSync(repo);
    const traversalPath = `${join(canonicalRepo, ".worktrees")}/../outside-worktree`;
    mkdirSync(join(canonicalRepo, "outside-worktree"), { recursive: true });

    const result = spawnSync(
      "bash",
      ["bin/remove-agent-worktree", outsidePath],
      {
        cwd: repo,
        encoding: "utf8",
      }
    );

    expect(result.status).toBe(1);
    expect(result.stderr).toContain("Refusing to remove path outside");

    const traversalResult = spawnSync(
      "bash",
      ["bin/remove-agent-worktree", traversalPath],
      {
        cwd: repo,
        encoding: "utf8",
      }
    );

    expect(traversalResult.status).toBe(1);
    expect(traversalResult.stderr).toContain("Refusing to remove path outside");
  });

  test("removes agent worktrees when the repo is accessed through a symlink", () => {
    const sandbox = makeTempDir("remove-agent-worktree-symlink-");
    const repo = join(sandbox, "repo");
    const repoLink = join(sandbox, "repo-link");
    const worktreePath = join(repo, ".worktrees", "agent-session");

    mkdirSync(join(repo, "bin"), { recursive: true });

    copyRepoScript("bin/remove-agent-worktree", repo);
    writeFileSync(join(repo, "README.md"), "hello\n");

    runGit(repo, ["init"]);
    runGit(repo, ["config", "user.email", "tests@example.com"]);
    runGit(repo, ["config", "user.name", "Test Runner"]);
    runGit(repo, ["add", "."]);
    runGit(repo, ["commit", "-m", "init"]);
    runGit(repo, ["worktree", "add", "--detach", worktreePath, "HEAD"]);

    symlinkSync(repo, repoLink);

    const result = spawnSync(
      "bash",
      ["bin/remove-agent-worktree", ".worktrees/agent-session"],
      {
        cwd: repoLink,
        encoding: "utf8",
      }
    );

    expect(result.status).toBe(0);
    expect(existsSync(worktreePath)).toBe(false);
  });
});
