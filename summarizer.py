import os
from openai import AzureOpenAI
from azure.identity import DefaultAzureCredential, get_bearer_token_provider
from html_cleaner import clean_html, chunk_text

# --- Azure OpenAI config ---
AZURE_ENDPOINT = os.getenv("AZURE_OPENAI_ENDPOINT", "https://summarizerturbo.openai.azure.com/")
DEPLOYMENT_NAME = os.getenv("AZURE_OPENAI_DEPLOYMENT", "gpt-5.1")
API_KEY = os.getenv("AZURE_OPENAI_KEY", "")
API_VERSION = "2025-04-01-preview"

client = AzureOpenAI(
    azure_endpoint=AZURE_ENDPOINT,
    api_key=API_KEY,
    api_version=API_VERSION,
)

# --- Entra ID (keyless) auth ---
token_provider = get_bearer_token_provider(
    DefaultAzureCredential(),
    "https://cognitiveservices.azure.com/.default"
)

client = AzureOpenAI(
    azure_endpoint=AZURE_ENDPOINT,
    azure_ad_token_provider=token_provider,
    api_version=API_VERSION,
)

# --- Prompts per mode ---
PROMPTS = {
    "tldr": (
        "Summarize the following web page content in 3 clear sentences. "
        "Be concise and capture the main point.\n\nContent:\n{text}"
    ),
    "bullets": (
        "Extract the 5 most important takeaways from the following web page content. "
        "Return them as a JSON array of strings, nothing else. "
        "Example: [\"Point one\", \"Point two\"]\n\nContent:\n{text}"
    ),
    "eli5": (
        "Explain the following web page content as if I am 5 years old. "
        "Use simple words and short sentences.\n\nContent:\n{text}"
    ),
    "facts": (
        "Extract only the verifiable facts and key data points from the following content. "
        "Return as a JSON array of strings, nothing else. "
        "Example: [\"Fact one\", \"Fact two\"]\n\nContent:\n{text}"
    ),
    "bias": (
        "Analyze the following web page content for tone, sentiment, and potential bias. "
        "Describe the overall sentiment (positive/negative/neutral), any detected political or "
        "ideological lean, and whether the writing appears objective or opinionated. "
        "Be concise.\n\nContent:\n{text}"
    ),
}


async def summarize(html_content: str, mode: str) -> dict:
    # 1. Clean HTML → plain text
    clean_text = clean_html(html_content)

    # 2. Count words before chunking (for metadata)
    word_count = len(clean_text.split())
    reading_time = max(1, round(word_count / 200))  # avg 200 wpm

    # 3. Truncate if too long
    text = chunk_text(clean_text)

    # 4. Build prompt
    prompt = PROMPTS[mode].format(text=text)

    # 5. Call Azure OpenAI
    response = client.chat.completions.create(
        model=DEPLOYMENT_NAME,
        messages=[
            {
                "role": "system",
                "content": "You are a helpful assistant that summarizes web page content accurately and concisely."
            },
            {
                "role": "user",
                "content": prompt
            }
        ],
        temperature=0.3,
        max_completion_tokens=800,
    )

    raw = response.choices[0].message.content.strip()

    # 6. Parse bullets/facts as list, others as plain string
    if mode in ["bullets", "facts"]:
        import json
        try:
            summary = json.loads(raw)
        except json.JSONDecodeError:
            # Fallback: split by newline if model didn't return JSON
            summary = [line.strip("- •").strip() for line in raw.splitlines() if line.strip()]
    else:
        summary = raw

    return {
        "mode": mode,
        "summary": summary,
        "word_count": word_count,
        "reading_time_minutes": reading_time,
    }
