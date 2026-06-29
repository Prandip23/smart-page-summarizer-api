from bs4 import BeautifulSoup
import re


def clean_html(html_content: str) -> str:
    """Strip HTML tags and return clean readable text."""

    soup = BeautifulSoup(html_content, "html.parser")

    # Remove script, style, nav, footer, ads — noise we don't want
    for tag in soup(["script", "style", "nav", "footer", "header", "aside", "form", "noscript"]):
        tag.decompose()

    text = soup.get_text(separator=" ")

    # Collapse whitespace
    text = re.sub(r'\s+', ' ', text).strip()

    return text


def chunk_text(text: str, max_chars: int = 12000) -> str:
    """
    Truncate text to max_chars to stay within token limits.
    GPT-5.1 has a large context window but we keep it focused
    on the main content for speed and cost.
    """
    if len(text) <= max_chars:
        return text

    return text[:max_chars] + "... [content truncated]"
