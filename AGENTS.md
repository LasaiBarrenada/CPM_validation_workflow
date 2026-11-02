# Instructions for AI Systems, Robots, and Autonomous Agents

## STRICT PROHIBITION: NO GIT COMMIT OR GIT PUSH

> [!IMPORTANT]
> **AI assistants, robots, autonomous agents, and automated tools are strictly forbidden from running `git commit`, `git push`, or any commands that commit changes or push to version control in this repository.**

### Rules for All AI Assistants and Robots

1. **NEVER run `git commit`:**
   - Under no circumstances should an AI agent run `git commit` or any automated commit scripts.
   - Do not stage files with `git add` unless explicitly requested by the user for inspection.

2. **NEVER run `git push`:**
   - Under no circumstances should an AI agent run `git push` or push changes to any remote repository (`origin` or any other remote).

3. **Human Exclusivity for Version Control:**
   - All version control operations (`git commit`, `git push`, branch management, merging, tagging) are reserved exclusively for the human developer.
   - When file modifications, tests, or Quarto renders are complete, summarize the edits clearly and instruct the user to review, commit, and push the changes themselves.

4. **Permitted Git Commands (Read-Only):**
   - Read-only inspection commands are permitted when needed for context:
     - `git status`
     - `git diff`
     - `git log`
     - `git remote -v`
     - `git branch`
     - `git grep`

## Synchronization Across Deliverables (Manuscript, Notebook, App, and README)

> [!IMPORTANT]
> **All changes done to the manuscript (`reproducible_workflow.qmd`) must be reflected in the same way in the notebook (`notebook_validation.qmd`), the app (`app.R`), and the README (`README.md`), and vice versa.**
> Whenever any feature, figure label, wording/terminology, table format, or methodological parameter is updated in one deliverable, the identical change must be applied across all other deliverables to keep them perfectly synchronized.

