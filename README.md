# Hermes × NotebookLM — Guide d'intégration

> Guide complet pour connecter Google NotebookLM à Hermes Agent (ou tout autre agent IA).
> Sans secrets, sans identifiants réels.

---

## Sommaire

- [Qu'est-ce que c'est ?](#quest-ce-que-cest-)
- [Prérequis](#prérequis)
- [Installation](#installation)
- [Authentification Google](#authentification-google)
- [CLI : utilisation de base](#cli--utilisation-de-base)
- [Workflows types](#workflows-types)
- [Intégration Hermes Agent](#intégration-hermes-agent)
- [Pièges & résolution](#pièges--résolution)
- [Référence rapide](#référence-rapide)

---

## Qu'est-ce que c'est ?

**NotebookLM** est un studio de connaissance IA de Google. Il peut :
- Ingérer des documents (PDF, texte, URL, YouTube)
- Générer 11 types d'artefacts : podcasts, slide decks, infographies, quiz, flashcards...
- Répondre à des questions sur le contenu ingéré
- Synthétiser de l'information complexe

**Le SDK `notebooklm-py`** permet d'interagir avec NotebookLM depuis Python et la CLI.

```
┌─────────────────────────────────────────────────────────┐
│                   Hermes Agent                           │
│  ┌──────────────────────────────────────────────────┐   │
│  │ Plugin hermes-notebooklm                          │   │
│  │ - notebooklm_ingest (ajouter une source)          │   │
│  │ - notebooklm_ask (poser une question)             │   │
│  │ - notebooklm_podcast (générer un podcast)         │   │
│  │ - viking_search (recherche OpenViking)            │   │
│  └──────────────────────┬───────────────────────────┘   │
│                         │                                │
└─────────────────────────┼────────────────────────────────┘
                          │
┌─────────────────────────▼────────────────────────────────┐
│              notebooklm-py SDK                           │
│  Auth cookies → Chromium + Xvfb login                    │
│  CLI: notebooklm [list|create|ask|generate]               │
│  API: notebooks, sources, chat, artifacts                 │
└─────────────────────────────────────────────────────────┘
                          │
                          ▼
┌─────────────────────────────────────────────────────────┐
│              Google NotebookLM                           │
│  Cloud AI : notebooks, sources, génération artefacts     │
└─────────────────────────────────────────────────────────┘
```

---

## Prérequis

- **Python 3.11+**
- **~1 Go RAM** (Chromium + Xvfb pour l'auth)
- **Un compte Google** (pas besoin de paiement — NotebookLM est gratuit)
- **Chrome/Chromium** installé (pour l'authentification initiale)
- **Xvfb** (serveur X virtuel — pour les serveurs headless)

---

## Installation

### 1. Installer le SDK

```bash
pip install notebooklm-py

# Vérifier
notebooklm --help
# → Liste des commandes disponibles
```

### 2. Installer Chromium + Xvfb (serveurs headless)

```bash
# Debian/Ubuntu
apt install -y chromium xvfb chromium-sandbox

# Vérifier
chromium --version
Xvfb :99 -screen 0 1280x1024x24 &
export DISPLAY=:99
```

### 3. Créer le répertoire de config

```bash
mkdir -p ~/.notebooklm/profiles/default
```

---

## Authentification Google

> ⚠️ **Étape la plus critique.** Google bloque les navigateurs headless. L'auth doit être faite avec un Chromium GUI (même sur Xvfb virtuel).

### Sur une machine avec écran (ou Xvfb)

```bash
# Lancer le login NotebookLM
notebooklm login

# Google ouvre un browser → connectez-vous à votre compte Google
# → Cliquez sur "Continuer" pour les permissions NotebookLM
# → Le token est sauvegardé dans ~/.notebooklm/profiles/default/storage_state.json
```

### Sur un serveur headless (VPS, LXC)

Script :
```bash
#!/bin/bash
# auth-notebooklm.sh — Authentification NotebookLM sur serveur headless

XVFB_DISPLAY=":99"
XVFB_SCREEN="0 1280x1024x24"

# Démarrer Xvfb
Xvfb $XVFB_DISPLAY -screen $XVFB_SCREEN &
XVFB_PID=$!
sleep 1

# Lancer Chromium avec anti-détection headless
export DISPLAY=$XVFB_DISPLAY
chromium --no-sandbox \
  --disable-gpu \
  --disable-dev-shm-usage \
  "https://notebooklm.google.com" &
CHROMIUM_PID=$!

# Lancement du CLI auth
notebooklm login

# Nettoyage
kill $CHROMIUM_PID 2>/dev/null
kill $XVFB_PID 2>/dev/null
```

### Vérifier l'authentification

```bash
notebooklm auth check
# → ✅ Auth OK — SID, HSID, SSID cookies présents

# Alternative — vérifier le fichier
python3 -c "
import json
with open('$HOME/.notebooklm/profiles/default/storage_state.json') as f:
    data = json.load(f)
cookies = {c['name']: c['value'][:20]+'...' for c in data.get('cookies', []) if c['name'] in ('SID','HSID','SSID')}
print(f'Cookies: {cookies}')
print(f'Status: {\"✅ OK\" if len(cookies)==3 else \"❌ Manquant\"} ') 
"
```

### Durée de vie du token

Les cookies Google **expirent après ~1 mois**. Vous devrez ré-authentifier périodiquement. Un cron mensuel peut le faire :

```bash
# Cron Hermes pour renouvellement mensuel (créé par l'agent)
notebooklm login --browser-cookies  # Utilise les cookies Chrome existants
```

---

## CLI : utilisation de base

### Notebooks

```bash
# Lister les notebooks
notebooklm list

# Créer un notebook
notebooklm create "Guide WireGuard"

# Définir le notebook par défaut (pour les commandes suivantes)
notebooklm use <notebook_id>
```

### Sources

```bash
# Ajouter un fichier local (auto-détection du type)
notebooklm source add /tmp/ma-doc.md --title "Ma Document"

# Ajouter une URL
notebooklm source add https://example.com/guide --title "Guide Web"

# Ajouter du texte brut
notebooklm source add "Contenu texte..." --title "Ma Source" --type text

# ⚠️ Attendre que la source soit traitée AVANT de générer
notebooklm source wait <source_id>

# Vérifier le contenu effectivement ingéré
notebooklm source fulltext <source_id>
# → Doit montrer des milliers de caractères, pas juste le nom du fichier
```

### Poser une question

```bash
# Question au notebook actif
notebooklm ask "Quels sont les concepts clés ?"

# Question à un notebook spécifique
notebooklm ask "Explique le protocole" --notebook <id>
```

### Générer des artefacts

```bash
# Podcast audio
notebooklm generate audio --language fr --no-wait

# Slide deck (présentation)
notebooklm generate slide-deck --language fr --format presenter --no-wait

# Infographie
notebooklm generate infographic --language fr --no-wait

# Attendre la complétion (peut prendre 3-15 minutes)
notebooklm artifact wait <artifact_id> --timeout 1200 --interval 15

# Vérifier le statut (non-bloquant)
notebooklm artifact poll <artifact_id>

# Télécharger
notebooklm download slide-deck /tmp/output.pdf --format pdf --force
notebooklm download slide-deck /tmp/output.pptx --format pptx --force
notebooklm download audio /tmp/podcast.mp3 --format mp3 --force
```

### Les 11 types d'artefacts

| Type | Description | `language=` | Use case |
|------|-------------|:----------:|----------|
| `audio` | Podcast (Audio Overview) | ✅ | Résumé audio |
| `video` | Vidéo synthèse | ✅ | Contenu visuel |
| `cinematic-video` | Style cinéma | ✅ | Présentation pro |
| `slide-deck` | Présentation slides | ✅ | Support de cours |
| `infographic` | Infographie | ✅ | Visuel récap |
| `report` | Rapport structuré | ✅ | Documentation |
| `study-guide` | Guide d'étude | ✅ | Apprentissage |
| `flashcards` | Flashcards | ❌ | Révision rapide |
| `quiz` | Questionnaire | ❌ | Auto-évaluation |
| `data-table` | Tableau de données | ✅ | Données structurées |
| `mind-map` | Carte mentale | ✅ | Organisation idées |

---

## Workflows types

### Workflow A : Création de contenu pédagogique

```bash
# 1. Préparer les sources (Hermes peut les rédiger)
# Exemple : 4 fichiers .md
# - 01-definition.md
# - 02-tutoriel.md
# - 03-faq.md
# - 04-bonnes-pratiques.md

# 2. Créer le notebook
notebooklm create "Guide MFA Office 365" --use

# 3. Ingérer chaque source
notebooklm source add /tmp/01-definition.md --title "Définition MFA"
notebooklm source wait <source_id_1>
notebooklm source add /tmp/02-tutoriel.md --title "Configuration pas à pas"
notebooklm source wait <source_id_2>
notebooklm source add /tmp/03-faq.md --title "FAQ erreurs courantes"
notebooklm source wait <source_id_3>
notebooklm source add /tmp/04-bonnes-pratiques.md --title "Bonnes pratiques"
notebooklm source wait <source_id_4>

# 4. Générer artefacts (en parallèle si possible)
notebooklm generate audio --language fr --no-wait
notebooklm generate infographic --language fr --no-wait

# 5. Attendre et télécharger
notebooklm artifact wait <audio_id> --timeout 1200 --interval 15 --background
notebooklm artifact wait <infographic_id> --timeout 1200 --interval 15 --background
```

### Workflow B : Recherche & synthèse

```bash
# 1. Ingérer des sources depuis le web
notebooklm create "Recherche Sécurité" --use
notebooklm source add https://example.com/article1 --title "Article 1"
notebooklm source wait <id>
notebooklm source add https://example.com/article2 --title "Article 2"
notebooklm source wait <id>

# 2. Poser des questions (NotebookLM synthétise à travers toutes les sources)
notebooklm ask "Quelles sont les vulnérabilités les plus critiques ?"
notebooklm ask "Quelles sont les recommandations principales ?"

# 3. Générer un rapport
notebooklm generate report --language fr --no-wait
```

### Workflow C : Podcast automatique depuis des docs techniques

```bash
# 1. Préparer les sources techniques (Hermes peut les chercher)
# 2. Créer notebook
notebooklm create "Podcast Automatique" --use
notebooklm source add /tmp/docs-techniques.md --title "Documentation"
notebooklm source wait <id>

# 3. Générer le podcast
notebooklm generate audio --language fr --no-wait

# 4. Attendre (10-15 minutes typiquement)
notebooklm artifact wait <id> --timeout 1200 --interval 15

# 5. Télécharger
notebooklm download audio /tmp/podcast-final.mp3 --format mp3 --force
```

---

## Intégration Hermes Agent

> ⚠️ **Le plugin Hermes-NotebookLM (`hermes-notebooklm`) est un projet privé.** Contactez l'auteur pour y accéder.

### Architecture du plugin

Le plugin expose 4 outils Hermes :

| Tool | Description |
|------|-------------|
| `notebooklm_ingest` | Ajoute un fichier, URL ou texte à un notebook |
| `notebooklm_ask` | Pose une question à un notebook |
| `notebooklm_podcast` | Génère un podcast Audio Overview |
| `viking_search` | Recherche dans OpenViking (complément RAG) |

### Installation (si vous avez accès au repo)

```bash
git clone <url-du-repo-prive> ~/.hermes/plugins/hermes-notebooklm
cd ~/.hermes/plugins/hermes-notebooklm
pip install -e .
```

Activer dans `~/.hermes/config.yaml` :
```yaml
plugins:
  enabled:
    - hermes-notebooklm
```

Puis redémarrer Hermes.

### Prérequis pour le plugin

- `notebooklm-py >= 0.7.0` installé
- Authentification Google valide (`~/.notebooklm/profiles/default/storage_state.json`)
- `.env` dans le répertoire du plugin ou `~/.hermes/` :
  ```bash
  NOTEBOOKLM_STORAGE_PATH=~/.notebooklm/profiles/default/storage_state.json
  NOTEBOOKLM_DEFAULT_NOTEBOOK=Mon Notebook
  ```

### Utilisation depuis Hermes

Une fois le plugin activé, l'agent peut :

```
"Utilise notebooklm pour ingérer ce fichier et créer un podcast en français"
"Demande à notebooklm : qu'est-ce que ce document explique ?"
"Crée un notebook 'Guide VPN' avec les fichiers attachés et génère un slide deck"
```

---

## Pièges & résolution

### Auth

| Problème | Cause | Solution |
|----------|-------|----------|
| `notebooklm login` ne s'ouvre pas | Navigateur headless détecté | Utiliser Chromium + Xvfb avec GUI |
| Cookies expirés | Auth vieille de >1 mois | Relancer `notebooklm login` |
| `SID missing in auth state` | Mauvaise session | Supprimer `storage_state.json`, ré-authentifier |
| `429 Too Many Requests` | Rate limit Google | Attendre 1h, réduire la cadence |
| `503 Backend Error` | Google temporairement indisponible | Attendre 15-30 min, réessayer |

### Sources

| Problème | Cause | Solution |
|----------|-------|----------|
| Source vide (30 chars) | `--type text` avec un chemin de fichier | Laisser l'auto-détection faire son travail. Supprimer et re-add sans `--type` |
| Source "Processing" bloqué | Fichier trop gros ou format non supporté | Diviser en fichiers plus petits, utiliser `.md` ou `.txt` |
| `source fulltext` montre le nom du fichier | Même cause — auto-détection contournée | Vérifier après chaque `source add` : `notebooklm source fulltext <id>` |

### Artefacts

| Problème | Cause | Solution |
|----------|-------|----------|
| Génération prend >15 min | Google charge + files d'attente | Utiliser `--no-wait` + `artifact wait` en background |
| `artifact wait` timeout (540s) | Timeout par défaut trop court | `--timeout 1200 --interval 15` |
| Artefact en erreur | Source pas traitée / invalide | Vérifier `source wait` avant `generate` |
| `slide-deck` en français mais slides en anglais | `language` pas supporté pour ce type | Utiliser `language=fr` mais accepter mix anglais |
| Pas de commande `artifact status` | CLI ne l'expose pas | Utiliser `artifact poll <id>` pour statut non-bloquant |

### CLI & SDK

| Problème | Cause | Solution |
|----------|-------|----------|
| `AuthTokens.from_storage()` AttributeError | `str` au lieu de `Path` | Toujours passer `Path(path)` et `await` |
| `add_text(notebook_id, content)` TypeError | 2 arguments au lieu de 3 | `add_text(notebook_id, title, content)` |
| `client.notebooks.list()` pas dispo | SDK expose `rpc_call`, pas des helpers | Utiliser la CLI (`notebooklm list`) |
| `socket.gaierror` sur login | DNS local bloque Google | Vérifier la connectivité Google |

---

## Référence rapide

### Commandes CLI

```bash
# Auth
notebooklm login                          # Auth browser
notebooklm login --browser-cookies        # Auth depuis cookies Chrome
notebooklm auth check                     # Vérifier auth

# Notebooks
notebooklm list                           # Lister
notebooklm create "Name"                  # Créer
notebooklm create "Name" --use            # Créer + définir comme actif
notebooklm use <id>                       # Définir actif

# Sources
notebooklm source add <path> --title "T"   # Ajouter fichier
notebooklm source add <url> --title "T"    # Ajouter URL
notebooklm source add "txt" --title "T" --type text  # Ajouter texte
notebooklm source wait <id>                # Attendre traitement
notebooklm source fulltext <id>            # Voir contenu ingéré
notebooklm source delete <id>              # Supprimer

# Chat
notebooklm ask "Question"                  # Poser question
notebooklm ask "Q" --notebook <id>        # Sur notebook spécifique

# Artifacts
notebooklm generate <type>                 # Lancer génération
notebooklm generate audio --language fr --no-wait   # Podcast FR async
notebooklm artifact wait <id> --timeout 1200 --interval 15  # Attendre
notebooklm artifact poll <id>              # Statut non-bloquant
notebooklm download <type> <path> --format pdf --force  # Télécharger
```

### Types d'artefacts disponibles

`audio`, `video`, `cinematic-video`, `slide-deck`, `infographic`, `report`, `mind-map`, `data-table`, `quiz`, `flashcards`, `study-guide`

### Chemins importants

| Fichier | Rôle |
|---------|------|
| `~/.notebooklm/profiles/default/storage_state.json` | Cookies d'auth Google |
| `~/.notebooklm/profiles/default/config.json` | Config du profil (notebook par défaut) |
| `~/.hermes/plugins/hermes-notebooklm/` | Plugin Hermes (si installé) |

---

## Fichiers livrés

```
📁 configs/
   └── .env.example           → Template de config du plugin
📁 scripts/
   ├── auth-notebooklm.sh     → Script auth headless (Xvfb + Chromium)
   └── health-check.sh        → Vérification auth + CLI
📄 AI_SUMMARY.md               → Résumé pour IA (10 secondes)
```

> Tous les fichiers utilisent des `<PLACEHOLDERS>` — copier, remplacer, exécuter.
