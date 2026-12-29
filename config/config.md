# Kamila Configuration Guide

## Environment Variables (Recommended for Secrets)

Set these in your shell profile (`~/.bashrc`, `~/.zshrc`, `~/.profile`) or before running:

```bash
# === AI / Ollama ===
export OLLAMA_HOST="http://localhost:11434"        # Ollama server URL
export KAMILA_NUM_CTX="32768"                       # Context window size
export KAMILA_MODEL="kamila:latest"                 # Model name

# === Web Search APIs ===
export SERPAPI_KEY="your-serpapi-key"               # Get from https://serpapi.com (100 free/month)
export SERPAPI_ENGINE="google"                      # google, duckduckgo, bing, yahoo, etc.

# === SearxNG (Self-hosted, no API key needed) ===
export SEARXNG_INSTANCE="http://localhost:8888"     # Run: docker run -d -p 8888:8080 searxng/searxng

# === System ===
export KAMILA_ALLOWED_DIRS="/home/user/Desktop,/home/user/Codes"  # Comma-separated allowed directories
```

---

## Quick Setup

### 1. SerpAPI (Easiest, 100 free searches/month)
```bash
# Get key from https://serpapi.com
export SERPAPI_KEY="a553ae183002bdef7cd60364ad8497f80e3ec2748a6357b2437aaef843f4d519"
export SERPAPI_ENGINE="google"  # or duckduckgo, bing, yahoo
```

### 2. SearxNG (Free, Self-hosted, No Limits)
```bash
# One-time setup
docker run -d --name searxng -p 8888:8080 searxng/searxng:latest

# Then
export SEARXNG_INSTANCE="http://localhost:8888"
```

### 3. Ollama (Required)
```bash
# Make sure Ollama is running
ollama serve

# Create Kamila model
ollama create kamila -f config/Modelfile
```

---

## Usage in Code

The system automatically reads from environment variables:

```julia
using Kamila.WebRetrieval

# Uses SERPAPI_KEY, SERPAPI_ENGINE from env automatically
config = WebSearchConfig(
    search_engine="serpapi",
    max_results=5
)
urls = web_search("Julia programming", config)

# Or SearxNG (uses SEARXNG_INSTANCE from env)
config = WebSearchConfig(
    search_engine="searxng",
    max_results=5
)
urls = web_search("Julia programming", config)
```

---

## All Config Options

| Variable | Default | Description |
|----------|---------|-------------|
| `OLLAMA_HOST` | `http://localhost:11434` | Ollama server URL |
| `KAMILA_NUM_CTX` | `32768` | Context window tokens |
| `KAMILA_MODEL` | `kamila:latest` | Model name |
| `SERPAPI_KEY` | (required for SerpAPI) | Get from serpapi.com |
| `SERPAPI_ENGINE` | `google` | google, duckduckgo, bing, yahoo, etc. |
| `SEARXNG_INSTANCE` | `http://localhost:8888` | Self-hosted SearxNG URL |
| `KAMILA_ALLOWED_DIRS` | Desktop, Pictures, Documents, Downloads, Trash, Codes | Comma-separated paths |

---

## Fallback Chain

The web search automatically falls back:
```
SerpAPI (if SERPAPI_KEY set)
    ↓ fails
SearxNG (if SEARXNG_INSTANCE running)
    ↓ fails
DuckDuckGo HTML scraping (CAPTCHA-prone)
    ↓ fails
Returns empty + warning
```

---

## For Development: Local .env File (Optional)

Create `.env` in project root (add to `.gitignore`):

```bash
# .env
SERPAPI_KEY=your-key-here
SERPAPI_ENGINE=google
SEARXNG_INSTANCE=http://localhost:8888
OLLAMA_HOST=http://localhost:11434
```

Then load it in Julia:
```julia
using DotEnv
DotEnv.config()  # Call once at startup
```

Install: `pkg> add DotEnv`
