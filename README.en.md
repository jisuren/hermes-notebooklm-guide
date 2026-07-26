# Hermes × NotebookLM — Integration Guide

> Complete guide to connecting Google NotebookLM with Hermes Agent (or any other AI agent).
> No secrets, no real credentials.

---

## Table of Contents

- [Overview](#overview)
- [Prerequisites](#prerequisites)
- [Installation](#installation)
- [Google Authentication](#google-authentication)
- [CLI Basics](#cli-basics)
- [Common Workflows](#common-workflows)
- [Hermes Agent Integration](#hermes-agent-integration)
- [Pitfalls & Troubleshooting](#pitfalls--troubleshooting)
- [Quick Reference](#quick-reference)

---

## Overview

**NotebookLM** is a Google AI knowledge studio. It can:
- Ingest documents (PDF, text, URL, YouTube)
- Generate 11 types of artifacts: podcasts, slide decks, infographics, quizzes, flashcards...
- Answer questions about ingested content
- Synthesize complex information

**The `notebooklm-py` SDK** provides Python + CLI access to NotebookLM.

```
┌─────────────────────────────────────────────────────────┐
│                   Hermes Agent                           │
│  ┌──────────────────────────────────────────────────┐   │
│  │ hermes-notebooklm Plugin                          │   │
│  │ - notebooklm_ingest (add a source)                │   │
│  │ - notebooklm_ask (ask a question)                 │   │
│  │ - notebooklm_podcast (generate a podcast)         │   │
│  │ - viking_search (OpenViking search)               │   │
│  └──────────────────────┬───────────────────────────┘   │
│                         │                                │
└─────────────────────────┼────────────────────────────────┘
                          │
┌─────────────────────────▼────────────────────────────────┐
│              notebooklm-py SDK                            │
│  Auth cookies → Chromium + Xvfb login                     │
│  CLI: notebooklm [list|create|ask|generate]               │
│  API: notebooks, sources, chat, artifacts                  │
└─────────────────────────────────────────────────────────┘
                          │
                          ▼
┌─────────────────────────────────────────────────────────┐
│              Google NotebookLM                            │
│  Cloud AI: notebooks, sources, artifact generation        │
└─────────────────────────────────────────────────────────┘
```

---

## Prerequisites

- **Python 3.11+**
- **~1 GB RAM** (Chromium + Xvfb for auth)
- **A Google account** (free — NotebookLM is free)
- **Chrome/Chromium** installed (for initial auth)
- **Xvfb** (virtual display server — for headless servers)

---

## Installation

### 1. Install the SDK

```bash
pip install notebooklm-py

# Verify
notebooklm --help
# → Lists available commands
```

### 2. Install Chromium + Xvfb (headless servers only)

```bash
# Debian/Ubuntu
apt install -y chromium xvfb chromium-sandbox

# Verify
chromium --version
Xvfb :99 -screen 0 1280x1024x24 &
export DISPLAY=:99
```

### 3. Create the config directory

```bash
mkdir -p ~/.notebooklm/profiles/default
```

---

## Google Authentication

> ⚠️ **Most critical step.** Google blocks headless browsers. Auth must be done with a GUI Chromium (even on virtual Xvfb).

### On a machine with a display (or Xvfb)

```bash
# Launch NotebookLM login
notebooklm login

# Google opens a browser → sign in to your Google account
# → Click "Continue" for NotebookLM permissions
# → Token is saved to ~/.notebooklm/profiles/default/storage_state.json
```

### On a headless server (VPS, LXC)

Script:
```bash
#!/bin/bash
# auth-notebooklm.sh — NotebookLM auth on headless servers

XVFB_DISPLAY=":99"
XVFB_SCREEN="0 1280x1024x24"

# Start Xvfb
Xvfb $XVFB_DISPLAY -screen $XVFB_SCREEN &
XVFB_PID=$!
sleep 1

# Launch Chromium with headless detection bypass
export DISPLAY=$XVFB_DISPLAY
chromium --no-sandbox \
  --disable-gpu \
  --disable-dev-shm-usage \
  "https://notebooklm.google.com" &
CHROMIUM_PID=$!

# Launch CLI auth
notebooklm login

# Cleanup
kill $CHROMIUM_PID 2>/dev/null
kill $XVFB_PID 2>/dev/null
```

### Verify authentication

```bash
notebooklm auth check
# → ✅ Auth OK — SID, HSID, SSID cookies present

# Alternative — check the file directly
python3 -c "
import json
with open('$HOME/.notebooklm/profiles/default/storage_state.json') as f:
    data = json.load(f)
cookies = {c['name']: c['value'][:20]+'...' for c in data.get('cookies', []) if c['name'] in ('SID','HSID','SSID')}
print(f'Cookies: {cookies}')
print(f'Status: {\"✅ OK\" if len(cookies)==3 else \"❌ Missing\"} ')
"
```

### Token lifetime

Google cookies **expire after ~1 month**. You'll need to re-authenticate periodically. A monthly cron job can handle this:

```bash
# Hermes cron for monthly renewal
notebooklm login --browser-cookies  # Uses existing Chrome cookies
```

---

## CLI Basics

### Notebooks

```bash
# List notebooks
notebooklm list

# Create a notebook
notebooklm create "WireGuard Guide"

# Set the default notebook (for subsequent commands)
notebooklm use <notebook_id>
```

### Sources

```bash
# Add a local file (auto-detects type)
notebooklm source add /tmp/my-doc.md --title "My Document"

# Add a URL
notebooklm source add https://example.com/guide --title "Web Guide"

# Add raw text
notebooklm source add "Text content..." --title "My Source" --type text

# ⚠️ Wait for the source to be processed BEFORE generating
notebooklm source wait <source_id>

# Verify the actual ingested content
notebooklm source fulltext <source_id>
# → Should show thousands of characters, not just the filename
```

### Ask questions

```bash
# Ask the active notebook
notebooklm ask "What are the key concepts?"

# Ask a specific notebook
notebooklm ask "Explain the protocol" --notebook <id>
```

### Generate artifacts

```bash
# Audio podcast
notebooklm generate audio --language en --no-wait

# Slide deck (presentation)
notebooklm generate slide-deck --language en --format presenter --no-wait

# Infographic
notebooklm generate infographic --language en --no-wait

# Wait for completion (can take 3-15 minutes)
notebooklm artifact wait <artifact_id> --timeout 1200 --interval 15

# Check status (non-blocking)
notebooklm artifact poll <artifact_id>

# Download
notebooklm download slide-deck /tmp/output.pdf --format pdf --force
notebooklm download slide-deck /tmp/output.pptx --format pptx --force
notebooklm download audio /tmp/podcast.mp3 --format mp3 --force
```

### The 11 artifact types

| Type | Description | `language=` | Use case |
|------|-------------|:----------:|----------|
| `audio` | Podcast (Audio Overview) | ✅ | Audio summary |
| `video` | Video synthesis | ✅ | Visual content |
| `cinematic-video` | Cinema style | ✅ | Pro presentations |
| `slide-deck` | Slide presentation | ✅ | Course material |
| `infographic` | Infographic | ✅ | Visual recap |
| `report` | Structured report | ✅ | Documentation |
| `study-guide` | Study guide | ✅ | Learning |
| `flashcards` | Flashcards | ❌ | Quick revision |
| `quiz` | Quiz questions | ❌ | Self-assessment |
| `data-table` | Data table | ✅ | Structured data |
| `mind-map` | Mind map | ✅ | Idea organization |

---

## Common Workflows

### Workflow A: Educational content creation

```bash
# 1. Prepare sources (Hermes can write these)
# Example: 4 .md files
# - 01-definition.md
# - 02-tutorial.md
# - 03-faq.md
# - 04-best-practices.md

# 2. Create notebook
notebooklm create "MFA Office 365 Guide" --use

# 3. Ingest each source
notebooklm source add /tmp/01-definition.md --title "MFA Definition"
notebooklm source wait <source_id_1>
notebooklm source add /tmp/02-tutorial.md --title "Step-by-step setup"
notebooklm source wait <source_id_2>
notebooklm source add /tmp/03-faq.md --title "Common errors FAQ"
notebooklm source wait <source_id_3>
notebooklm source add /tmp/04-best-practices.md --title "Best practices"
notebooklm source wait <source_id_4>

# 4. Generate artifacts (in parallel if possible)
notebooklm generate audio --language en --no-wait
notebooklm generate infographic --language en --no-wait

# 5. Wait and download
notebooklm artifact wait <audio_id> --timeout 1200 --interval 15 --background
notebooklm artifact wait <infographic_id> --timeout 1200 --interval 15 --background
```

### Workflow B: Research & synthesis

```bash
# 1. Ingest web sources
notebooklm create "Security Research" --use
notebooklm source add https://example.com/article1 --title "Article 1"
notebooklm source wait <id>
notebooklm source add https://example.com/article2 --title "Article 2"
notebooklm source wait <id>

# 2. Ask questions (NotebookLM synthesizes across all sources)
notebooklm ask "What are the most critical vulnerabilities?"
notebooklm ask "What are the main recommendations?"

# 3. Generate a report
notebooklm generate report --language en --no-wait
```

### Workflow C: Automated podcast from technical docs

```bash
# 1. Prepare technical sources (Hermes can find these)
# 2. Create notebook
notebooklm create "Auto Podcast" --use
notebooklm source add /tmp/technical-docs.md --title "Documentation"
notebooklm source wait <id>

# 3. Generate podcast
notebooklm generate audio --language en --no-wait

# 4. Wait (10-15 minutes typically)
notebooklm artifact wait <id> --timeout 1200 --interval 15

# 5. Download
notebooklm download audio /tmp/podcast-final.mp3 --format mp3 --force
```

---

## Hermes Agent Integration

> ⚠️ **The Hermes plugin (`hermes-notebooklm`) is a private project.** Contact the author for access.

### Plugin architecture

The plugin exposes 4 Hermes tools:

| Tool | Description |
|------|-------------|
| `notebooklm_ingest` | Add a file, URL, or text to a notebook |
| `notebooklm_ask` | Ask a question against a notebook |
| `notebooklm_podcast` | Generate an Audio Overview |
| `viking_search` | Search OpenViking (complementary RAG) |

### Installation (if you have access to the repo)

```bash
git clone <private-repo-url> ~/.hermes/plugins/hermes-notebooklm
cd ~/.hermes/plugins/hermes-notebooklm
pip install -e .
```

Enable in `~/.hermes/config.yaml`:
```yaml
plugins:
  enabled:
    - hermes-notebooklm
```

Then restart Hermes.

### Plugin prerequisites

- `notebooklm-py >= 0.7.0` installed
- Valid Google auth (`~/.notebooklm/profiles/default/storage_state.json`)
- `.env` in the plugin directory or `~/.hermes/`:
  ```bash
  NOTEBOOKLM_STORAGE_PATH=~/.notebooklm/profiles/default/storage_state.json
  NOTEBOOKLM_DEFAULT_NOTEBOOK=My Notebook
  ```

### Usage from Hermes

Once the plugin is active, the agent can respond to:

```
"Use notebooklm to ingest this file and create a podcast in English"
"Ask notebooklm: what does this document explain?"
"Create a 'VPN Guide' notebook with attached files and generate a slide deck"
```

---

## Pitfalls & Troubleshooting

### Auth

| Problem | Cause | Solution |
|---------|-------|----------|
| `notebooklm login` doesn't open | Headless browser detected | Use Chromium + Xvfb with GUI |
| Expired cookies | Auth older than ~1 month | Re-run `notebooklm login` |
| `SID missing in auth state` | Wrong session | Delete `storage_state.json`, re-authenticate |
| `429 Too Many Requests` | Google rate limit | Wait 1h, reduce cadence |
| `503 Backend Error` | Google temporarily unavailable | Wait 15-30 min, retry |

### Sources

| Problem | Cause | Solution |
|---------|-------|----------|
| Empty source (30 chars) | `--type text` with a file path | Let auto-detection work. Delete and re-add without `--type` |
| Source stuck on "Processing" | File too large or unsupported format | Split into smaller files, use `.md` or `.txt` |
| `source fulltext` shows filename | Same — auto-detection bypassed | Verify after every `source add`: `source fulltext <id>` |

### Artifacts

| Problem | Cause | Solution |
|---------|-------|----------|
| Generation takes >15 min | Google load + queues | Use `--no-wait` + `artifact wait` in background |
| `artifact wait` timeout (540s) | Default timeout too short | `--timeout 1200 --interval 15` |
| Artifact error | Source not processed / invalid | Verify `source wait` before `generate` |
| No `artifact status` command | CLI doesn't expose it | Use `artifact poll <id>` for non-blocking status |

### CLI & SDK

| Problem | Cause | Solution |
|---------|-------|----------|
| `AuthTokens.from_storage()` AttributeError | `str` instead of `Path` | Always pass `Path(path)` and `await` it |
| `add_text(notebook_id, content)` TypeError | 2 arguments instead of 3 | `add_text(notebook_id, title, content)` |
| `client.notebooks.list()` not available | SDK exposes `rpc_call`, not helpers | Use the CLI (`notebooklm list`) |
| `socket.gaierror` on login | DNS blocking Google | Check Google connectivity |

---

## Quick Reference

### CLI commands

```bash
# Auth
notebooklm login                          # Browser auth
notebooklm login --browser-cookies        # Auth from Chrome cookies
notebooklm auth check                     # Verify auth status

# Notebooks
notebooklm list                           # List
notebooklm create "Name"                  # Create
notebooklm create "Name" --use            # Create + set as active
notebooklm use <id>                       # Set active

# Sources
notebooklm source add <path> --title "T"   # Add file
notebooklm source add <url> --title "T"    # Add URL
notebooklm source add "txt" --title "T" --type text  # Add text
notebooklm source wait <id>                # Wait for processing
notebooklm source fulltext <id>            # View ingested content
notebooklm source delete <id>              # Delete

# Chat
notebooklm ask "Question"                  # Ask question
notebooklm ask "Q" --notebook <id>        # Ask specific notebook

# Artifacts
notebooklm generate <type>                 # Start generation
notebooklm generate audio --language en --no-wait     # Podcast async
notebooklm artifact wait <id> --timeout 1200 --interval 15  # Wait
notebooklm artifact poll <id>              # Non-blocking status
notebooklm download <type> <path> --format pdf --force  # Download
```

### Available artifact types

`audio`, `video`, `cinematic-video`, `slide-deck`, `infographic`, `report`, `mind-map`, `data-table`, `quiz`, `flashcards`, `study-guide`

### Important paths

| File | Role |
|------|------|
| `~/.notebooklm/profiles/default/storage_state.json` | Google auth cookies |
| `~/.notebooklm/profiles/default/config.json` | Profile config (default notebook) |
| `~/.hermes/plugins/hermes-notebooklm/` | Hermes plugin (if installed) |

---

## Included files

```
📁 configs/
   └── .env.example           → Plugin config template
📁 scripts/
   ├── auth-notebooklm.sh     → Headless auth script (Xvfb + Chromium)
   └── health-check.sh        → Auth + CLI verification
📄 AI_SUMMARY.md               → 10-second AI summary
📄 AI_SUMMARY.en.md            → English 10-second AI summary
```

> All config files use `<PLACEHOLDERS>` — copy, replace, execute.
