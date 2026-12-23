# Use Report-Server-Monitoring with ChatGPT or Codex

## Repository access

Open this checkout as the working project. Its repository-scoped skill is [pbirs-monitoring](../.agents/skills/pbirs-monitoring/SKILL.md); [AGENTS.md](../AGENTS.md) contains repository guidance. Codex discovers project skills under `.agents/skills`. Claude Code loads the identical copy in `.claude/skills/pbirs-monitoring/` (keep the two `SKILL.md` files the same). If an already-running session does not show it, reload the session and select the skill explicitly.

Example request:

> Use $pbirs-monitoring to investigate failed scheduled refreshes and slow dashboards; start with read-only diagnostics.

The skill requires this checkout's tools and docs. Keep the checkout available; copying only the skill folder into a user-level skills directory is insufficient for this repository-bound workflow. No global installation is required to work inside the checkout.

## Chat without filesystem or command execution

Attach `AGENTS.md`, the selected `SKILL.md`, `README.md` and the smallest source/example named by the skill that your task needs. Tell the model what result you want and which target version or input applies. Request full proposed files and commands; execution, server and UI checks remain pending until someone actually runs them. If your chat cannot access the clone, a local path in a message does not give it those files.

فارسی: اسکیل، README و فایل مرتبط با مسئله را به گفت‌وگو بده و بخواه از روی همان فایل‌ها کار کند. اگر امکان اجرای کد ندارد، نتیجهٔ تست یا تغییر سرور را انجام‌شده گزارش نکند.

## Verify scope

Use the commands in the skill and repository docs for the affected workflow. Keep private inputs local. A successful static check is separate from a live query, host rendering, deployment or publication.

Skill discovery and format: [official OpenAI documentation](https://learn.chatgpt.com/docs/build-skills).
