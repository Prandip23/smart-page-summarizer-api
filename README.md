# 🧠 Smart Page Summarizer API

> The AI backend powering the **[Turbo Browser Extension](https://github.com/Prandip23/turbo-browser-extension)** — a FastAPI service deployed on Azure App Service that processes web page content through Azure OpenAI (`gpt-5.1`) and returns intelligent summaries in five modes.

![Python](https://img.shields.io/badge/Python-3.12-blue)
![FastAPI](https://img.shields.io/badge/FastAPI-0.138-green)
![Azure App Service](https://img.shields.io/badge/Azure-App%20Service-0078D4)
![Azure OpenAI](https://img.shields.io/badge/Azure-OpenAI%20gpt--5.1-purple)
![Azure APIM](https://img.shields.io/badge/Azure-API%20Management-orange)

---

## ⚠️ Deploy This First

This API is a **required dependency** for the Turbo Browser Extension. You must deploy this repo before setting up the extension.

**Correct setup order:**

```
Step 1 → Deploy this repo (smart-page-summarizer-api)
Step 2 → Get your APIM endpoint + subscription key
Step 3 → Set up the Turbo Browser Extension with those values
         https://github.com/Prandip23/turbo-browser-extension
```

If you set up the extension first, the AI tab will show an error until the API is deployed and the key is configured.

---

## 🔗 Part of the Turbo Browser Ecosystem

This API is the **cloud backend** for the Turbo Browser Extension. It is not a standalone product — it works in tandem with the extension:

```
Turbo Browser Extension (Brave / Chrome)
  https://github.com/Prandip23/turbo-browser-extension
        │
        │  POST /summarize
        │  Header: Ocp-Apim-Subscription-Key: <your-key>
        ▼
Azure API Management          <- authentication, rate limiting
        │
        ▼
Smart Page Summarizer API     <- this repo
  FastAPI on Azure App Service
        │
        ▼
Azure OpenAI gpt-5.1          <- summarization engine
```

The extension sends raw HTML from the active browser tab. This API cleans it, chunks it if needed, and returns a structured summary rendered in the **AI ✦** popup tab.

---

## 🚀 Quick Start — Full Deployment

### Prerequisites
- Azure subscription
- Azure CLI installed (`az --version`)
- PowerShell
- Python 3.11+ (for local development only)

### Step 1 — Clone this repo

```bash
git clone https://github.com/Prandip23/smart-page-summarizer-api.git
cd smart-page-summarizer-api
```

### Step 2 — Edit deploy.ps1

Open `scripts/deploy.ps1` and update:
```powershell
$APIM_EMAIL = "your-email@example.com"   # change this
```

### Step 3 — Run deployment

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\deploy.ps1
```

This creates:
- Resource Group
- Azure App Service (Linux B1, Python 3.12)
- Azure OpenAI resource + gpt-5.1 deployment
- Azure API Management instance

The script will pause and ask you to get the OpenAI API key from `ai.azure.com`. Follow the on-screen instructions.

### Step 4 — Configure APIM (after ~30 mins)

APIM takes 20-30 minutes to provision. Once ready:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\configure-apim.ps1
```

### Step 5 — Get your APIM subscription key

```
Azure Portal
  -> API Management -> summarizer-apim
    -> Subscriptions
      -> Show Keys -> copy Primary Key
```

Your API endpoint will be:
```
https://YOUR-APIM-NAME.azure-api.net/summarizer/summarize
```

### Step 6 — Set up the browser extension

Now go to the **[Turbo Browser Extension](https://github.com/Prandip23/turbo-browser-extension)** repo and follow its README to configure `api_client.js` with your endpoint and key.

---

## 🏗️ Architecture

```
+-------------------------------------------------------+
|               Azure Cloud                             |
|                                                       |
|  +---------------------+                             |
|  |  Azure API Management|  <- rate limit, auth        |
|  +----------+----------+                             |
|             |                                        |
|  +----------v----------+                             |
|  |  Azure App Service   |  <- Linux B1, Python 3.12  |
|  |  FastAPI + Uvicorn   |                            |
|  +----------+----------+                             |
|             |                                        |
|  +----------v----------+                             |
|  |  Azure OpenAI        |  <- gpt-5.1 deployment     |
|  +---------------------+                             |
+-------------------------------------------------------+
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
Ocp-Apim-Subscription-Key: <your-apim-key>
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
| Deployment | PowerShell + Azure CLI |

---

## 📁 Project Structure

```
smart-page-summarizer-api/
├── main.py              # FastAPI app, routes
├── summarizer.py        # Azure OpenAI integration, prompt builder
├── html_cleaner.py      # HTML to plain text + chunking
├── requirements.txt     # Python dependencies
├── startup.sh           # App Service startup script
├── .gitignore           # Excludes .env, app.zip
├── README.md            # This file
└── scripts/
    ├── deploy.ps1       # Full Azure deployment
    ├── configure-apim.ps1  # APIM API + policies setup
    └── teardown.ps1     # Delete all resources
```

---

## ⚙️ Local Development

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

## 🔐 Security Notes

- API keys stored as **App Service environment variables** — never in code
- `.env` excluded from version control via `.gitignore`
- APIM handles **subscription key validation** and **rate limiting** (10 calls/min)
- Managed Identity assigned `Cognitive Services OpenAI User` role on the OpenAI resource

---

## 🗺️ Roadmap

- [ ] Add response caching in APIM (same URL = one OpenAI call)
- [ ] Terraform all infrastructure
- [ ] Add Private Endpoints for zero-trust networking
- [ ] GitHub Actions CI/CD pipeline
- [ ] Streaming responses for faster UI feedback
- [ ] Multilingual summarization support

---

## 🔗 Related Repository

**[Turbo Browser Extension](https://github.com/Prandip23/turbo-browser-extension)** — the Brave/Chrome extension that calls this API. Includes real-time queue detection, DNS prefetch injection, performance timing, and per-feature toggles including an AI summarizer tab powered by this backend.

---

## 📄 License

MIT — free to use, modify, and distribute.
