# Hermes × NotebookLM — AI Summary (10s read)
> Guide public pour connecter Google NotebookLM à Hermes (ou tout agent IA).

## C'est quoi ?

**NotebookLM** = studio de connaissance IA Google. Ingère des docs, génère podcasts/slides/quiz.
**notebooklm-py** = SDK Python + CLI pour y accéder depuis un agent.
**Plugin Hermes** (privé) → expose 4 outils : `ingest`, `ask`, `podcast`, `viking_search`.

## Architecture

```
Agent Hermes → Plugin (4 outils) → notebooklm-py SDK → Google NotebookLM cloud
                                    ↕
                               CLI (notebooklm [list|create|ask|generate])
                                    ↕
                            Auth: cookies Google (storage_state.json)
                            Login: Chromium + Xvfb (serveur headless)
```

## Prérequis

- Python 3.11+, pip
- Chromium + Xvfb (pour l'auth sur serveur headless)
- Compte Google gratuit

## Install

```bash
pip install notebooklm-py
notebooklm login          # → ouvre Chromium → auth Google
notebooklm auth check     # → ✅ cookies OK
```

## CLI rapide

```bash
notebooklm create "Mon Notebook" --use
notebooklm source add /tmp/doc.md --title "Ma Source"
notebooklm source wait <id>                    # ← OBLIGATOIRE avant generate
notebooklm generate audio --language fr --no-wait
notebooklm artifact wait <id> --timeout 1200 --interval 15
notebooklm download audio /tmp/podcast.mp3 --format mp3
```

## Pièges critiques (checklist)

| Piège | Solution |
|-------|----------|
| `--type text` avec un chemin = source vide (30 chars) | Laisser auto-détection. Vérifier avec `source fulltext` |
| `source wait` oublié avant `generate` | Artefact en erreur silencieuse |
| Génération > 15 min, timeout | `--no-wait` + `artifact wait` en background avec timeout 1200 |
| Cookies expirent ~1 mois | Relancer `notebooklm login` mensuellement |
| `add_text(notebook_id, content)` 2 args | Nécessite 3 args : `(notebook_id, title, content)` |
| Google headless detection | Xvfb + Chromium GUI, pas de `--headless` |
| `artifact status` n'existe pas | Utiliser `artifact poll <id>` |
| SDK Python complexe (rpc_call) | Préférer la CLI pour tout usage courant |

## Workflow podcast

```bash
1. Hermes rédige 3-5 fichiers .md (définition, tutoriel, FAQ, bonnes pratiques)
2. notebooklm create "Sujet" --use
3. Pour chaque fichier : source add → source wait
4. notebooklm generate audio --language fr --no-wait
5. Attendre 5-15 min → artifact wait
6. Download → podcast MP3 livré à l'utilisateur
```

## Plugin Hermes (⚠️ privé)

4 outils : `notebooklm_ingest`, `notebooklm_ask`, `notebooklm_podcast`, `viking_search`.
Install : `git clone <privé> ~/.hermes/plugins/ && pip install -e .`
Config : `NOTEBOOKLM_STORAGE_PATH` + `NOTEBOOKLM_DEFAULT_NOTEBOOK` dans `.env`.

## Types d'artefacts (11)

`audio`, `video`, `cinematic-video`, `slide-deck`, `infographic`, `report`,
`mind-map`, `data-table`, `quiz`, `flashcards`, `study-guide`
