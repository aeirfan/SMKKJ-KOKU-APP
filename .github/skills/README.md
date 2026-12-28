# Oracle Skills Subset — SMKKJ KOKU

Curated subset of [oracle/skills](https://github.com/oracle/skills) copied at upstream commit `c49153f` (`c49153f27308b7cfafa2eb8c583bf22b18d20b88`).

Oracle's Universal Permissive License (UPL-1.0) notice is preserved in [LICENSE.txt](./LICENSE.txt).

## Included Subset

Selected to match `SMKKJ_KOKU_APP` (`mmdVersion: 26.2.0+3479` in `smkkj koku app/.apex/apexlang.json`) and the requirements documented under `docs/`:

- **`apex/`** (Oracle APEX 26.2 only — `apexlang-26-1-*` intentionally excluded to avoid version drift):
  - `SKILL.md`
  - `apexlang-router/`
  - `apexlang-26-2-inventory/`
  - `apexlang-26-2-example-applications/`
  - `apexlang-compile/`
  - `apexlang-deploy/`
- **`db/`** (8 PRD-aligned categories only):
  - `SKILL.md`
  - `agent/` — safe DML, destructive-op guards, idempotency, ORA- error catalog
  - `design/` — ERD and relational modeling
  - `devops/` — repeatable schema migrations and testing
  - `features/` — includes `oracle-apex.md`
  - `plsql/` — packages, triggers, error handling, code quality
  - `security/` — least privilege, auditing, RLS/VPD
  - `sql-dev/` — bind variables, SQL injection avoidance, best practices
  - `sqlcl/` — scripting, DDL generation, diff, formatting

Excluded upstream domains and folders: `fusion/`, `graal/`, `oci/`, `apex/apexlang-26-1-*`, and the remaining 13 `db/` categories (`admin`, `agent-engine`, `appdev`, `architecture`, `backup-recovery`, `containers`, `data-guard`, `frameworks`, `migrations`, `monitoring`, `ords`, `performance`, `vecdb`).

## Dual Agent Discovery (GitHub Copilot + Antigravity)

- **GitHub Copilot** reads skills directly from `.github/skills/`.
- **Antigravity** reads `.agents/skills.json`, which registers both `.github/skills` (top-level `apex` and `db`) and `.github/skills/apex` (all 5 nested `apexlang-*` skills) from this single copy.

## SQLcl Prerequisite for Compile/Deploy Scripts

The helper scripts inside `apex/apexlang-compile/` and `apex/apexlang-deploy/` require `SQLCL_BIN` to be set to the absolute path of your SQLcl executable (and `SQLCL_CONNECTION_STRING` for deployment). Install SQLcl and configure those environment variables before running validation or import scripts.

## Refreshing from Upstream

Run from the repository root in PowerShell:

```powershell
$tmp = ".tmp-oracle-skills"
try {
  git clone --filter=blob:none --no-checkout --depth 1 https://github.com/oracle/skills $tmp
  Push-Location $tmp
  git sparse-checkout set --no-cone `
    /LICENSE.txt `
    /apex/SKILL.md `
    /apex/apexlang-router/ `
    /apex/apexlang-26-2-inventory/ `
    /apex/apexlang-26-2-example-applications/ `
    /apex/apexlang-compile/ `
    /apex/apexlang-deploy/ `
    /db/SKILL.md `
    /db/agent/ `
    /db/design/ `
    /db/devops/ `
    /db/features/ `
    /db/plsql/ `
    /db/security/ `
    /db/sql-dev/ `
    /db/sqlcl/
  git checkout
  git rev-parse --short HEAD
  Pop-Location
  foreach ($item in @("LICENSE.txt", "apex", "db")) {
    Remove-Item -Path ".github\skills\$item" -Recurse -Force -ErrorAction SilentlyContinue
    Copy-Item -Path "$tmp\$item" -Destination ".github\skills\$item" -Recurse -Force
  }
} finally {
  Remove-Item -Path $tmp -Recurse -Force -ErrorAction SilentlyContinue
}
```

After updating, record the new commit SHA in this file and leave project files outside `.github/skills/` untouched.
