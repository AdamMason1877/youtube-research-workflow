# One-shot YouTube Research for Codex

Turn a YouTube search into a deduplicated research brief without copying twenty links by hand.

Click one shortcut, type a search in the Chrome window it opens, and let a dedicated Codex task collect the first organic video results, request detailed summaries through YouTube's Ask interface, merge overlapping ideas, preserve source attribution, and report anything it could not access.

This is intentionally **one-shot**. It does not install a recurring automation, watch browser history, or poll Chrome in the background.

## What gets installed

- A **YouTube Research** desktop shortcut
- A local configuration for one Codex task and one Chrome profile
- A generated workflow file containing that machine's local data paths
- Private state, summaries, and reports stored outside this Git repository

No searches, watch history, summaries, reports, usernames, installation paths, or Codex task IDs are included in this repository.

## Requirements

- Windows 10 or Windows 11
- The Codex desktop app
- Google Chrome
- The ChatGPT browser extension installed and enabled in the Chrome profile used for research
- A signed-in YouTube session in that profile
- YouTube's **Ask** or **Ask YouTube** feature for the videos being processed
- Optional: the Gemini desktop app for the configured fallback

Availability of YouTube Ask varies by account, region, and video. The workflow explicitly lists videos it cannot summarize.

## Quick start

### 1. Download the repository

Use **Code → Download ZIP** on GitHub and extract it, or clone it:

```powershell
git clone https://github.com/AdamMason1877/youtube-research-workflow.git
cd youtube-research-workflow
```

### 2. Prepare a dedicated Codex task

Create one Codex task for the reports and give it a recognizable title, such as **YouTube Research**. Copy that task's link; the installer accepts either the complete link or its thread ID.

Keeping the workflow in a dedicated task prevents launch messages and reports from mixing with unrelated work.

### 3. Choose a Chrome profile

Use a separate Chrome profile if you do not want research searches affecting your personal YouTube recommendations. In that profile:

1. Sign in to the YouTube account you want to use.
2. Install and enable the ChatGPT browser extension.
3. Visit `chrome://version` and note the final folder shown by **Profile Path**, such as `Default` or `Profile 4`.

The installer also lists the Chrome profiles it can detect.

### 4. Run the installer

Open PowerShell in the extracted repository and run:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\Install.ps1
```

The installer asks for:

- the Chrome profile directory;
- the dedicated Codex task link or thread ID; and
- the visible Codex task title.

It installs to `%LOCALAPPDATA%\YouTubeResearchWorkflow` by default and creates a desktop shortcut. To pin it, right-click **YouTube Research** on the desktop and choose **Pin to taskbar**.

For scripted installation:

```powershell
.\Install.ps1 `
  -CodexTask "codex://threads/00000000-0000-0000-0000-000000000000" `
  -TaskTitle "YouTube Research" `
  -ChromeProfileDirectory "Profile 4" `
  -NonInteractive
```

Replace the example thread ID and profile directory with your own values.

## Use it

1. Click **YouTube Research**.
2. Wait for the configured Chrome profile and Codex task to open.
3. Search YouTube in the opened window.
4. Leave that results tab open while Codex works.
5. Return to the dedicated Codex task for the final report.

The marker remains valid for four hours, allowing time to enter a query. After the result set is claimed, the marker is consumed. Clicking the shortcut again starts a separate one-shot run.

## Validate an installation

Run the installed launcher without starting research:

```powershell
& "$env:LOCALAPPDATA\YouTubeResearchWorkflow\Start-YouTubeResearch.ps1" `
  -ConfigPath "$env:LOCALAPPDATA\YouTubeResearchWorkflow\config.json" `
  -ValidateOnly
```

It reports whether Chrome, the generated workflow, the state file, and Codex are available.

## Troubleshooting

### Chrome opens, but nothing appears in Codex

The desktop shortcut must target the installed PowerShell launcher—not `chrome.exe`. Re-run `Install.ps1` to recreate it. Also confirm the configured Codex task still exists and its title matches `codexTaskTitle` in the local `config.json`.

### Codex cannot see the Chrome tab

Confirm that the ChatGPT browser extension is installed and enabled in the exact Chrome profile opened by the shortcut. Extensions are profile-specific.

### The wrong Chrome profile opens

Open the local `config.json`, correct `chromeProfileDirectory`, and rerun the installer. Chrome profile display names and profile directory names are not always identical.

### Ask YouTube is missing for some videos

That is expected for unsupported videos or accounts. The workflow retries the rendered control, attempts the configured Gemini fallback, and then marks the video unavailable without inventing a summary.

### The launcher pastes into the wrong place

Avoid typing or changing focus during the brief launch sequence. The launcher uses Windows UI Automation and keyboard input to submit the instruction to the dedicated Codex task.

## Remove it

Delete the **YouTube Research** desktop/taskbar shortcut and then remove `%LOCALAPPDATA%\YouTubeResearchWorkflow`. That local folder contains configuration and generated research data, so back up any reports you want to keep first.

## Development and privacy checks

Run:

```powershell
.\tests\Validate-Package.ps1
```

The validation checks PowerShell syntax, required templates, JSON configuration, machine-specific paths, known personalized tokens, and accidental runtime artifacts. GitHub Actions runs the same check on every push and pull request.

See [docs/architecture.md](docs/architecture.md) for the data flow and maintenance notes.

## License

MIT
