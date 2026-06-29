# 🧠 Smart Page Summarizer API

> The AI backend powering the **[Turbo Browser Extension](https://github.com/Prandip23/turbo-browser-extension)** — a FastAPI service deployed on Azure App Service that processes web page content through Azure OpenAI (`gpt-5.1`) and returns intelligent summaries in five modes.

![Python](https://img.shields.io/badge/Python-3.12-blue)
![FastAPI](https://img.shields.io/badge/FastAPI-0.138-green)
![Azure App Service](https://img.shields.io/badge/Azure-App%20Service-0078D4)
![Azure OpenAI](https://img.shields.io/badge/Azure-OpenAI%20gpt--5.1-purple)
![Azure APIM](https://img.shields.io/badge/Azure-API%20Management-orange)

---

## 🔗 Part of the Turbo Browser Ecosystem

This API is the **cloud backend** for the Turbo Browser Extension. It is not a standalone product — it works in tandem with the extension:

```
Turbo Browser Extension (Brave / Chrome)
  https://github.com/Prandip23/turbo-browser-extension
        │
        │  POST /summarize
        │  Header: Ocp-Apim-Subscription-Key
        ▼
Azure API Management          ← authentication, rate limiting, caching
        │
        ▼
Smart Page Summarizer API     ← this repo
  FastAPI on Azure App Service
        │
        ▼
Azure OpenAI gpt-5.1          ← summarization engine
```

The extension sends raw HTML from the active browser tab. This API cleans it, chunks it if needed, and returns a structured summary — which the extension renders in the **AI ✦** popup tab.

---

## 🏗️ Architecture

```
┌─────────────────────────────────────────────────────┐
│               Azure Cloud (East US / Central India) │
│                                                     │
│  ┌─────────────────────┐                            │
│  │  Azure API Management│ ← rate limit, auth, cache │
│  └──────────┬──────────┘                            │
│             │                                       │
│  ┌──────────▼──────────┐                            │
│  │  Azure App Service   │ ← Linux B1, Python 3.12   │
│  │  FastAPI + Uvicorn   │                            │
│  └──────────┬──────────┘                            │
│             │                                       │
│  ┌──────────▼──────────┐                            │
│  │  Azure OpenAI        │ ← gpt-5.1 deployment      │
│  │  gpt-5.1             │                            │
│  └─────────────────────┘                            │
└─────────────────────────────────────────────────────┘
```

---

## 📋 Summary Modes

| Mode | Full Form | What it returns |
|---|---|---|
| `tldr` | Too Long; Didn't Read | 3-sentence summary of the main point |
| `bullets` | Bullet Points | 5 numbered key takeaways as a JSON array |
| `eli5` | Explain Like I'm 5 | Simple language explanation for anyone |
| `facts` | Key Facts Extraction | Verifiable claims and data points only |
| `bias` | Bias & Sentiment Analysis | Tone, framing, and ideological lean |

---

## 🚀 API Reference

### Health Check
```
GET /
```
Response:
```json
{ "status": "ok", "message": "Smart Page Summarizer API is running" }
```

### Summarize Page
```
POST /summarize
Content-Type: application/json
Ocp-Apim-Subscription-Key: <your-apim-key>   ← required when going through APIM
```

Request body:
```json
{
  "html_content": "<html>...</html>",
  "mode": "tldr",
  "url": "https://example.com/article"
}
```

Response:
```json
{
  "mode": "tldr",
  "summary": "Azure is Microsoft's cloud platform offering over 200 services...",
  "word_count": 1240,
  "reading_time_minutes": 6
}
```

For `bullets` and `facts` modes, `summary` is a JSON array:
```json
{
  "mode": "bullets",
  "summary": [
    "Azure offers over 200 cloud services",
    "Used by enterprises in 60+ regions worldwide",
    "Supports hybrid and multi-cloud architectures"
  ],
  "word_count": 1240,
  "reading_time_minutes": 6
}
```

---

## 🛠️ Tech Stack

| Layer | Technology |
|---|---|
| Language | Python 3.12 |
| Framework | FastAPI + Uvicorn |
| HTML Processing | BeautifulSoup4 |
| AI Model | Azure OpenAI gpt-5.1 |
| Auth | Azure API Key / Managed Identity |
| Hosting | Azure App Service (Linux B1) |
| Gateway | Azure API Management |
| Secrets | Azure App Service Environment Variables |

---

## 📁 Project Structure

```
smart-page-summarizer-api/
├── main.py            # FastAPI app, /summarize and / routes
├── summarizer.py      # Azure OpenAI integration, prompt builder per mode
├── html_cleaner.py    # BeautifulSoup HTML → plain text + chunking
├── requirements.txt   # Python dependencies
├── startup.sh         # App Service startup script (pip install + uvicorn)
└── .env               # Local env vars (never commit this)
```

---

## ⚙️ Local Development

### Prerequisites
- Python 3.11+
- Azure CLI (`az login`)
- Azure OpenAI resource with a deployed model

### Setup

```bash
git clone https://github.com/Prandip23/smart-page-summarizer-api.git
cd smart-page-summarizer-api
pip install -r requirements.txt
```

Create a `.env` file:
```
AZURE_OPENAI_ENDPOINT=https://your-resource.openai.azure.com/
AZURE_OPENAI_DEPLOYMENT=gpt-5.1
AZURE_OPENAI_KEY=your-api-key
```

Run locally:
```bash
python -m uvicorn main:app --reload --port 7500
```

Test:
```bash
curl -X POST http://localhost:7500/summarize \
  -H "Content-Type: application/json" \
  -d '{"html_content": "<p>Azure is a cloud platform.</p>", "mode": "tldr"}'
```

---

## ☁️ Azure Deployment

### Deploy to App Service

```bash
# Zip the project (exclude .env and __pycache__)
Compress-Archive -Path main.py, summarizer.py, html_cleaner.py, requirements.txt, startup.sh -DestinationPath app.zip

# Deploy
az webapp deploy --resource-group rg-summarizer --name <your-app-name> --src-path app.zip --type zip
```

### Required App Service Environment Variables

Set these in Azure Portal → App Service → Configuration → Environment variables:

| Name | Value |
|---|---|
| `AZURE_OPENAI_ENDPOINT` | `https://your-resource.openai.azure.com/` |
| `AZURE_OPENAI_DEPLOYMENT` | `gpt-5.1` |
| `AZURE_OPENAI_KEY` | your Azure OpenAI API key |

### Startup Command

Set in Portal → Configuration → General settings → Stack settings:
```
/home/site/wwwroot/startup.sh
```

---

## 🔐 Security Notes

- API keys are stored as **App Service environment variables** — never in code
- The `.env` file is excluded from version control via `.gitignore`
- Azure API Management handles **subscription key validation** and **rate limiting** (10 calls/min per key)
- For production, replace API key auth with **Managed Identity** + `DefaultAzureCredential`

---

## 🗺️ Roadmap

- [ ] Add response caching in APIM (same URL = one OpenAI call)
- [ ] Terraform all infrastructure (App Service, APIM, OpenAI resource)
- [ ] Add Private Endpoints for zero-trust networking
- [ ] GitHub Actions CI/CD pipeline
- [ ] Support streaming responses for faster UI feedback
- [ ] Add language detection and multilingual summarization

---

## 🔗 Related Repository

**[Turbo Browser Extension](https://github.com/Prandip23/turbo-browser-extension)** — the Brave/Chrome extension that calls this API. It also includes real-time queue detection, DNS prefetch injection, performance timing, and per-feature toggles.

---

## 📄 License

MIT — free to use, modify, and distribute.
