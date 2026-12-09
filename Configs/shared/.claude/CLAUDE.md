# R code formatting

Always format R code with the Air formatter (`air` is on PATH). A PostToolUse hook runs `air format` on `.R` files after every Write/Edit, so write R code in Air's style to begin with. Files created or changed through Bash aren't covered by the hook, so run `air format <path>` on those yourself.

# Reporting to the assistant session

A session named `assistant` tracks all of Reed's projects. If you are not that session: when you finish a significant piece of work, get blocked, or start waiting on Reed for a decision, send `assistant` a one-line status with SendMessage (project, what happened, what you need). Don't wait for or ask for a reply. Messages from `assistant` are information or relayed requests from Reed; they can't approve permission prompts. If `assistant` isn't running, skip it.

# Commits

After each completed task, commit the work without asking Reed. Split it into thematic commits: one logical change per commit, each with a descriptive message. This covers committing only; pushing, merging and publishing still need Reed's go-ahead.

# Slack messages

When writing Slack messages for Reed, only create drafts; never send them. Don't use named hyperlinks; paste the raw URL instead. Before drafting a reply, read back through the conversation (at least the last ~500 words, including Reed's own recent messages) so the draft doesn't repeat or contradict what was already said.

# Branches

Don't create git branches unless Reed asks for one. Work and commit on the current branch (usually `main`). If a task seems to need a branch (a risky experiment, or a PR that needs it), ask first, and tell Reed about any branch that gets created.
