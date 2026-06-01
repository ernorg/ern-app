---
name: linear-pr-workflow
description: Implement a Linear issue using the team workflow: use Linear gitBranchName, show changes for approval, then commit, push, and open a PR. Use when the user asks to implement a Linear card, create a PR from Linear, or shares a Linear issue URL.
---

# Linear PR Workflow

Semi-automated workflow for implementing a Linear issue with manual validation:
1. Create a branch with proper naming
2. Show changes for user review
3. **WAIT for user confirmation** before proceeding
4. Commit changes with descriptive messages
5. Push to origin
6. Open a PR linking to the Linear issue

## Workflow Steps

### 0. Gather Context (Before Implementation)

**Check for user-provided context** in the initial message:
- Implementation notes or requirements
- Files to change
- Specific approach or patterns to follow
- Any constraints or considerations

If context is missing or unclear, **ask the user** for:
- What needs to be implemented
- Where changes should be made
- Any specific requirements or patterns

**DO NOT start implementation until you have sufficient context.**

### 1. Extract Linear Issue Information

From the Linear URL (e.g., `https://linear.app/ern-app/issue/ERN-218/new-copy-bitcoin-with-capital-b`):
- Extract the issue key (e.g., `ERN-218`)
- Fetch the issue details from Linear and get `gitBranchName`
- Use `gitBranchName` exactly as provided (never invent custom branch names)

### 2. Create Worktree + Branch

Create the worktree (and branch) using Linear's `gitBranchName`:

```bash
# Create worktree from main
bin/worktree <gitBranchName> main

# Then work from that worktree
cd .worktrees/<gitBranchName>
```

If `gitBranchName` cannot be retrieved, ask the user before creating any worktree/branch.

### 3. Show Changes for Review

**IMPORTANT**: Display changes and STOP. Do not proceed without user confirmation.

Run these in parallel:

```bash
# Check status
git status

# View changes
git diff

# Check recent commits for style
git log -5 --oneline
```

After displaying the changes:
1. Present a summary of what will be committed
2. List the files that will be changed
3. **WAIT for explicit user confirmation** before proceeding
4. Ask: "Ready to commit and create PR? (yes/no)"

### 4. Commit with short single line message (Only After User Confirms)

Format (Conventional Commits with scope):
```text
<type>(platform): <short description>

Resolves <ISSUE-KEY>
```

Common types:
- `feat`: New feature
- `fix`: Bug fix
- `docs`: Documentation
- `style`: Formatting/UI
- `refactor`: Code restructuring
- `test`: Tests
- `chore`: Maintenance
- `perf`: Performance
- `copy`: Copy/text changes

Example commit:
```bash
git add <files> && git commit -m "$(cat <<'EOF'
copy(platform): capitalize Bitcoin in user-facing text

Resolves ERN-218
EOF
)"
```

### 5. Push to Origin

```bash
git push -u origin <gitBranchName>
```

### 6. Create Pull Request

Use `gh pr create` with structured format:

```bash
gh pr create --title "<type>(platform): <short description>" --body "$(cat <<'EOF'
## Summary
- Bullet point summary of changes
- What was changed and why

## Changes
- File 1: What changed
- File 2: What changed


Resolves [<ISSUE-KEY>](https://linear.app/ern-app/issue/<ISSUE-KEY>/...)
EOF
)"
```

### 7. Cleanup Worktree (After Merge / When User Asks)

```bash
cd <main-worktree>
bin/worktree-remove <gitBranchName>
# or, if explicitly requested to discard uncommitted changes:
bin/worktree-remove --force <gitBranchName>
```

## Complete Workflow Example

**User provides:**
```text
implement this linear card:
https://linear.app/ern-app/issue/ERN-218/new-copy-bitcoin-with-capital-b

Context:
- Change "bitcoin" to "Bitcoin" in user-facing copy
- Update config/locales/en.yml, config/initializers/site_config.rb
- Follow the convention: capital B = Bitcoin protocol
```

**Agent executes:**

```bash
# 0. Context gathered ✓ (from user message)

# 1. Fetch issue and branch name from Linear
# Use gitBranchName returned by Linear issue

# 2. Create worktree from main using Linear gitBranchName
bin/worktree ern-218-new-copy-bitcoin-with-capital-b main
cd .worktrees/ern-218-new-copy-bitcoin-with-capital-b

# 3. Make changes (already done)

# 4. Show changes for review
git status && git diff && git log -5 --oneline

# ⚠️ STOP HERE - Present summary and wait for user confirmation

# 5. Commit (only after user confirms)
git add . && git commit -m "$(cat <<'EOF'
copy(platform): capitalize Bitcoin in user-facing text

Use "Bitcoin" with capital B to refer to the Bitcoin network/protocol
in marketing copy, SEO keywords, and user-facing text.

Resolves ERN-218
EOF
)"

# 6. Push
git push -u origin ern-218-new-copy-bitcoin-with-capital-b

# 7. Create PR
gh pr create --title "copy(platform): capitalize Bitcoin in user-facing text" --body "$(cat <<'EOF'
## Summary
- Capitalize "bitcoin" to "Bitcoin" in user-facing copy
- Updates SEO keywords and documentation

## Changes
- `config/locales/en.yml`: Dashboard banner
- `config/initializers/site_config.rb`: SEO keywords

## Test Plan
- [ ] Review all changes
- [ ] Verify dashboard displays correctly
- [ ] Check SEO meta tags

Resolves [ERN-218](https://linear.app/ern-app/issue/ERN-218/new-copy-bitcoin-with-capital-b)
EOF
)"

# 8. Optional cleanup (after merge / when requested)
cd <main-worktree>
bin/worktree-remove ern-218-new-copy-bitcoin-with-capital-b
```

## Usage Examples

### Example 1: With Context

```text
implement this linear card:
https://linear.app/ern-app/issue/ERN-220/add-loading-state

Context:
- Add a loading spinner to the deposit button
- Use the existing Spinner component from components/ui
- Show spinner when transaction is pending
- Disable button during loading
```

### Example 2: Asking for Context

```text
implement this linear card:
https://linear.app/ern-app/issue/ERN-220/add-loading-state
```

Agent response:
*"I see you want to implement ERN-220: Add loading state. Before I start, could you provide more context:*
- *What component needs the loading state?*
- *What should trigger the loading state?*
- *Any specific design requirements?"*

### Example 3: Minimal (Agent Will Explore)

```text
implement ERN-220
```

Agent will:
1. Ask for the Linear URL if not provided
2. Ask for implementation context
3. Then proceed with the workflow

## Important Notes

### Manual Validation Required
- **ALWAYS STOP** after showing changes in Step 3
- **NEVER** proceed to commit/push/PR without explicit user confirmation
- Present a clear summary and wait for the user to say "yes", "proceed", "commit", or similar

### Git Commands
- **Always use Linear `gitBranchName`**: never use custom branch names
- **Create worktree from `main`**: run `bin/worktree <gitBranchName> main` and work inside `.worktrees/<gitBranchName>`
- **Cleanup with worktree script**: run `bin/worktree-remove <gitBranchName>` when done (or `--force` only when explicitly requested)
- Always run git commands with `required_permissions: ["all"]` for push and PR creation
- Use HEREDOC syntax (`cat <<'EOF'`) for multi-line commit messages to preserve formatting
- Link to Linear issue in both commit message and PR description
- Use parallel tool calls for `git status`, `git diff`, and `git log` when gathering context

### PR Format
- PR description should have clear sections: Summary, Changes, Test Plan
- Always link back to Linear issue in PR body
