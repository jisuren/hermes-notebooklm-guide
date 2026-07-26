# Hermes × NotebookLM — AI Summary (10s read)
> Public guide to connect Google NotebookLM to Hermes (or any AI agent).

## What is it?

**NotebookLM** = Google AI knowledge studio. Ingests docs, generates podcasts/slides/quizzes.
**notebooklm-py** = Python SDK + CLI to access it from an agent.
**Hermes plugin** (private) → exposes 4 tools: `ingest`, `ask`, `podcast`, `viking_search`.

## Architecture

```
Agent Hermes → Plugin (4 tools) → notebooklm-py SDK → Google NotebookLM cloud
                                   ↕
                              CLI (notebooklm [list|create|ask|generate])
                                   ↕
                           Auth: Google cookies (storage_state.json)
                           Login: Chromium + Xvfb (headless servers)
```

## Prerequisites

- Python 3.11+, pip
- Chromium + Xvfb (for auth on headless servers)
- Free Google account

## Install

```bash
pip install notebooklm-py
notebooklm login          # → opens Chromium → Google auth
notebooklm auth check     # → ✅ cookies OK
```

## Quick CLI

```bash
notebooklm create "My Notebook" --use
notebooklm source add /tmp/doc.md --title "My Source"
notebooklm source wait <id>                    # ← REQUIRED before generate
notebooklm generate audio --language en --no-wait
notebooklm artifact wait <id> --timeout 1200 --interval 15
notebooklm download audio /tmp/podcast.mp3 --format mp3
```

## Critical pitfalls (checklist)

| Pitfall | Solution |
|---------|----------|
| `--type text` with a path = empty source (30 chars) | Let auto-detection work. Verify with `source fulltext` |
| Forgot `source wait` before `generate` | Artifact silently errors |
| Generation > 15 min, timeout | `--no-wait` + background `artifact wait` with timeout 1200 |
| Cookies expire ~1 month | Re-run `notebooklm login` monthly |
| `add_text(notebook_id, content)` 2 args | Needs 3 args: `(notebook_id, title, content)` |
| Google headless detection | Xvfb + GUI Chromium, not `--headless` |
| `artifact status` doesn't exist | Use `artifact poll <id>` |
| Python SDK complex (rpc_call) | Prefer CLI for all regular usage |

## Podcast workflow

```bash
1. Hermes writes 3-5 .md files (definition, tutorial, FAQ, best practices)
2. notebooklm create "Topic" --use
3. For each file: source add → source wait
4. notebooklm generate audio --language en --no-wait
5. Wait 5-15 min → artifact wait
6. Download → MP3 podcast delivered to user
```

## Hermes plugin (⚠️ private)

4 tools: `notebooklm_ingest`, `notebooklm_ask`, `notebooklm_podcast`, `viking_search`.
Install: `git clone <private> ~/.hermes/plugins/ && pip install -e .`
Config: `NOTEBOOKLM_STORAGE_PATH` + `NOTEBOOKLM_DEFAULT_NOTEBOOK` in `.env`.

## 11 artifact types

`audio`, `video`, `cinematic-video`, `slide-deck`, `infographic`, `report`,
`mind-map`, `data-table`, `quiz`, `flashcards`, `study-guide`
