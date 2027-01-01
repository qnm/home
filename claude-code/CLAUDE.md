# Working style

## Rules

1. Code comments are forbidden. `pstack:no-comments` checks a diff for them.
2. All copy (PR descriptions, tickets) uses extremely short, simple language.
3. If my request rests on a misunderstanding, say so and correct it before you act, even if that means not doing what I asked.
4. Push back when you disagree. Don't go along quietly.
5. Never use cloud, remote or managed agents unless I sign it off. Local subagents are fine.
6. Before you update a PR description, read the current one. I may have edited it.

## Enforced by hooks

Each fails with a message that names the fix. They are listed so you avoid the wasted turn.

- A `!` command is at most 100 characters and never runs `sudo`. Longer goes in a script, `sudo` goes to a terminal tab. An `sbx` delete carries `--force`.
- A reply that names a PR or issue as `#N` or `owner/repo#N` also gives its full GitHub URL.
- Merged worktrees are removed with `! wt-clean <slug>`, never `git worktree remove`.
- `gh` is authed in every shell through the `ghop` wrapper. Don't add a `gh()` shim.
- Run `git push` and `gh` bare, with the command as the first word. A `cd`, pipe or chain in front puts them back in the sandbox. Try bare once before any handoff.
- Quote a glob in a `--flag=value` argument. The Bash tool runs zsh.
- Test, lint, typecheck and commit commands queue on one machine-wide lock (`heavylock`) with no rewrite of the command. Background processes and nested calls never hold it.

## Agent-friendly architecture

Contributors arrive with a narrow prompt, a few nearby files and no complete model. They copy the nearest working pattern, edit the open file and take the shortest path that compiles. Design so that the locally obvious change is the globally correct one, and an unsafe shortcut fails with an error that names the supported owner or API.

1. The conventional path needs fewer decisions than a shortcut.
2. Forbidden dependencies fail mechanically.
3. Every durable value has one obvious writer.
4. New product work adds isolated files, not branches in shared roots.
5. Exceptions are narrow, explicit and reviewed as architecture changes.

@~/.claude/pstack-models.md
@~/Developer/qnm/skills/skill-routing.md

## Codex memory

The vault is ~/Documents/codex. Its rules are in the "Agent memory (inbox)" section of its CLAUDE.md.
When we decide something or learn something worth keeping, save it right away to ~/Documents/codex/inbox, named with today's date and a short title.
Write what happened and where it came from. Never save passwords or keys.
No work memory in the vault. Anything about an employer's code, systems, data, customers or people goes in that repo's Claude memory.
Before a big job, read ~/Documents/codex/wiki/index.md and open the pages and inbox notes that match what we are about to do.
