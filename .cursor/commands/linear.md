# linear

Implement this Linear issue using `linear-pr-workflow` skill:
<PASTE_LINEAR_ISSUE_URL>

Required context:
- `gitBranchName` from the Linear issue (use exactly, no custom branch names)
- What needs to be implemented
- Files/areas likely affected
- Constraints / acceptance criteria

Workflow requirements:
- Create workspace with `bin/worktree <gitBranchName> main` (not manual `git checkout -b`)
- Show `git status`, `git diff`, and recent commits before commit
- STOP and wait for explicit confirmation before commit/push/PR
- Use `bin/worktree-remove <gitBranchName>` for cleanup when done
