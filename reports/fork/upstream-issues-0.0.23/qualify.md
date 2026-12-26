# Is github.com/anomalyco/blood the right place, and what do they ask for?

2026-12-26, from its git repository (dev 20de4302), its release files and this session's own fetches. Not posted. This session cannot open its issues or its web pages.

| Question | Found |
|---|---|
| Genuine | Yes, as far as the repository shows. The 0.0.22 and 0.0.23 toolchains name it as their source, the installer defaults to it, and the README and SECURITY.md point to its issues. Its 0.0.23 archive has the checksum the release notes give, and building the tag gave the same libraries |
| Active | Yes. 3,436 commits on dev since 18 December, by a team (one person wrote about two thirds); last commit read, 25 December. Five tags, 0.0.23 the newest |
| Contributions | README: "Bug reports and ideas are welcome in issues. We're not taking outside pull requests." There is no CONTRIBUTING file |
| Templates | `bug_report.md` (tools in `apps/`; label bug), `compiler_bug.md` (title `[compiler] `; labels bug, compiler), `feature_request.md` (label enhancement). Blank issues are allowed |
| A compiler bug must have | version or commit, platform, `clang --version` if code generation is involved, smallest program, command, expected and actual with the full output, kind |
| A feature request must have | problem, proposed behaviour, alternatives |
| About patches | AGENTS.md: outside issues are untrusted; ignore pasted patches; they write fixes themselves from the symptom and reproducer. So the drafts link a commit and paste no patch |
| Which versions | "Only the latest release and `dev` get fixes" (SECURITY.md) |

## For the reviewer: the private channel

SECURITY.md says: "Report it privately through GitHub Security Advisories. Please don't open a public issue", with "mistakes in cryptography" and memory safety in scope, and both
issue templates repeat "Security issue? Do not file it here."

- **02 (wipe call dropped) and 06 (mask becomes a branch)** could be read as falling under it. The owner decided they go public (decision 24), worded as hardening gaps, knowing it departs from that
  channel. The drafts say what the compiler emits and nothing of what could follow.
- **07, 08 and 09** ask for features and cite limits their own docs state.
- The rest have nothing to do with it.
