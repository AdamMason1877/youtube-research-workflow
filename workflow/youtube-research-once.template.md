# One-shot YouTube research workflow

This workflow may run only in direct response to the installed desktop shortcut. Never create, enable, or depend on a recurring automation, heartbeat, browser-history monitor, or background poller.

## Shortcut gate

Before any browser access, read both files:

- `{{STATE_PATH}}`
- `{{MARKER_PATH}}`

Browser access is allowed only when either:

1. the state file contains an incomplete run previously started from a valid shortcut marker and that run must be resumed; or
2. the marker exists, has `status` equal to `armed`, and its `expiresAtUtc` is still in the future.

If neither condition is true, end quietly without inspecting Chrome, the in-app browser, or browser history. The desktop shortcut is the only valid way to create the marker. Never create or arm it from within Codex.

If a valid marker is armed, use the `chrome:control-chrome` skill and inspect live Chrome user tabs with `browser.user.openTabs`; never use `browser.tabs.list`, browser history, or the Codex in-app browser. Consider only live tabs whose URL contains `youtube.com/results?search_query=` and whose `lastOpened` timestamp is at or after `armedAtUtc`.

If no qualifying results tab exists yet, remain in this one-shot task and make short, spaced checks until the user completes a YouTube search or the marker expires. Do not create a recurring automation. If the marker expires without a search, end quietly.

Choose the newest qualifying results tab and claim that exact tab before interacting. Once its ordered eligible result IDs are captured, change the marker status to `consumed`, record `consumedAtUtc`, and store the marker `runId` with the search state so an interrupted run can resume without rearming.

## Detection and state

Keep state in `{{STATE_PATH}}`, keyed by normalized search query and ordered top-result video IDs. Save individual generated summaries under `{{SUMMARY_DIRECTORY}}` and final reports under `{{REPORT_DIRECTORY}}`.

- If the qualifying search and ordered result IDs match a completed run, consume the marker and end quietly.
- If a shortcut-triggered prior run is incomplete, resume it and do not start another result set until it finishes.
- Save state after every video so an interrupted run can resume.

## Result selection

Capture the first {{MAX_RESULTS}} distinct organic video results in visible order. Exclude ads, Shorts-only links, playlists, channel pages, and duplicate video IDs. If fewer eligible videos exist, process all and report the actual count.

For every selected result, record its position, title, channel or author, canonical YouTube watch URL, and video ID.

## Ask YouTube workflow

Open each selected video through YouTube's signed-in Chrome interface, pause playback, and use the video's **Ask** or **Ask YouTube** panel.

Determine Ask availability from the rendered page control itself. Query the live Ask button directly and, when visual state and an interactive snapshot disagree, trust the rendered control and retry the direct locator after the page settles. Never treat a partial DOM or accessibility snapshot as proof that Ask is absent. If the button is visible but the first click stalls, retry the same live control before using the fallback.

Ask exactly:

> Provide a detailed, structured summary of this video. Include the central thesis or purpose, every major point, methods or evidence, examples, conclusions, caveats, and actionable takeaways. Be specific, preserve important numbers, names, and useful timestamps, and avoid repetition.

If the visible Send button does not submit, press Enter from the focused Ask textbox. If necessary, use the built-in **Summarize the video** action first and then send the detailed follow-up. Extract only the generated answer. If Ask is loading, wait briefly and retry once.

## Gemini fallback

If Ask or Ask YouTube is unavailable for a selected video, keep that video's canonical YouTube watch page current and use the Gemini desktop app. Invoke its current-page or page-context capability for that exact watch page and send exactly the same detailed-summary prompt.

Extract only Gemini's generated answer. If it is loading, wait briefly and retry once. If Gemini cannot access the page or cannot generate the summary after the retry, record the video as unavailable. Never invent notes and never use the Codex in-app browser for this fallback.

## Aggregation and delivery

Normalize every generated summary into atomic notes. Semantically deduplicate across videos: state each substantive point once and attach every supporting source as `Channel — Video title` with its canonical YouTube link. Merge only genuinely equivalent claims; keep conflicting, qualified, or materially different claims separate.

Organize the report by useful themes inferred from the content. Include:

- a short synthesis;
- deduplicated notes with complete attribution;
- a source index in original result order;
- coverage; and
- an explicit unavailable-video list.

Never claim unavailable videos were summarized. Deliver the report in this Codex task only after this newly shortcut-triggered search has been processed. Do not comment on an invalid or expired marker, waiting for a search, an already-completed result set, or any other no-change condition.
