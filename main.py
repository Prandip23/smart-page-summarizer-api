from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel
from summarizer import summarize
from typing import Optional

app = FastAPI(
    title="Smart Page Summarizer API",
    description="Summarizes web page content using Azure OpenAI",
    version="1.0.0"
)

# Allow browser extension to call this API
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


class SummarizeRequest(BaseModel):
    html_content: str
    mode: Optional[str] = "tldr"   # tldr | bullets | eli5 | facts | bias
    url: Optional[str] = ""


class SummarizeResponse(BaseModel):
    mode: str
    summary: str | list
    word_count: int
    reading_time_minutes: int


@app.get("/")
def health_check():
    return {"status": "ok", "message": "Smart Page Summarizer API is running"}


@app.post("/summarize", response_model=SummarizeResponse)
async def summarize_page(request: SummarizeRequest):
    if not request.html_content:
        raise HTTPException(status_code=400, detail="html_content is required")

    if request.mode not in ["tldr", "bullets", "eli5", "facts", "bias"]:
        raise HTTPException(status_code=400, detail="Invalid mode. Use: tldr, bullets, eli5, facts, bias")

    result = await summarize(request.html_content, request.mode)
    return result
