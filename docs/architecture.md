# How the workflow fits together

The repository contains only reusable code and templates. Installation creates the user-specific pieces locally.

```text
Install.ps1
  ├─ asks for the Codex task and Chrome profile
  ├─ writes local config.json
  ├─ renders the workflow template with local data paths
  └─ creates the YouTube Research desktop shortcut

Desktop shortcut
  └─ Start-YouTubeResearch.ps1
       ├─ writes a four-hour, one-shot marker
       ├─ opens YouTube in the configured Chrome profile
       ├─ opens the configured Codex task
       └─ submits the generated workflow instruction

Codex task
  ├─ validates the marker before browser access
  ├─ waits for a new YouTube results page
  ├─ processes the first eligible organic results
  ├─ stores resumable state after every video
  └─ delivers a deduplicated, source-linked report
```

## Privacy boundary

The repository never needs the user's queries, video IDs, generated summaries, report content, Chrome profile name, Codex task ID, or installation path. Those values are written beneath the selected installation directory and are ignored by Git.

## Local files

| File or directory | Purpose |
| --- | --- |
| `config.json` | Machine-specific configuration created by the installer |
| `generated/youtube-research-once.md` | Workflow instructions rendered with absolute local paths |
| `data/youtube-shortcut-armed.json` | Short-lived authorization marker written by the shortcut |
| `data/youtube-search-state.json` | Resumable per-search state |
| `data/youtube-summaries/` | Individual video summaries |
| `data/reports/` | Aggregated reports |

## Why the marker exists

The marker prevents the Codex task from inspecting Chrome continuously. A browser check is allowed only after the user launches the shortcut, and the marker expires automatically. This keeps the workflow explicitly user-initiated and one-shot.

## Components that may require maintenance

The launcher uses Windows UI Automation to focus the configured Codex task and submit the instruction. Accessibility labels can change between Codex desktop releases. The YouTube Ask interface can also change. Keep selectors narrow, validate rendered controls, and preserve the Gemini fallback and unavailable-video behavior.
