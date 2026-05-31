import json
import os
import time

import openai
from dotenv import load_dotenv
from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from openai import OpenAI
from pydantic import BaseModel

load_dotenv()

app = FastAPI()
app.add_middleware(
    CORSMiddleware,
    allow_origin_regex=r"http://localhost:\d+|http://127.0.0.1:\d+",
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)
client = OpenAI(
    api_key=os.getenv("OPENROUTER_API_KEY"),
    base_url="https://openrouter.ai/api/v1",
    max_retries=0,
)

MAX_RETRIES = 3
RETRY_DELAY_SECONDS = 1.0
PRIMARY_MODEL = os.getenv("GRAMMAR_MODEL", "deepseek/deepseek-v4-flash:free")
FALLBACK_MODEL = os.getenv("FALLBACK_GRAMMAR_MODEL")


class GrammarRequest(BaseModel):
    text: str


def build_prompt(text: str) -> str:
    return f"""
You are an English grammar teacher for language learners.

Analyze the sentence below and return ONLY valid JSON.

Output format:
{{
  "suggestions": [
    {{
      "corrected": "string",
      "rule": "string",
      "explanation": "string",
      "difficulty": "Beginner"
    }}
  ]
}}

Keep corrections conservative and educational.
Focus on the most important grammar issue.
Do not add any extra text outside JSON.

Sentence:
{text}
"""


def get_model_response(prompt: str):
    last_error = None

    def call_model(model_name: str):
        return client.responses.create(
            model=model_name,
            input=[
                {"role": "system", "content": "You are an English grammar teacher."},
                {"role": "user", "content": prompt},
            ],
        )

    for attempt in range(MAX_RETRIES):
        try:
            return call_model(PRIMARY_MODEL)
        except openai.RateLimitError as exc:
            last_error = exc
            if attempt == MAX_RETRIES - 1:
                break
            time.sleep(RETRY_DELAY_SECONDS * (2 ** attempt))
        except openai.APIStatusError as exc:
            if exc.status_code == 429:
                last_error = exc
                if attempt == MAX_RETRIES - 1:
                    break
                time.sleep(RETRY_DELAY_SECONDS * (2 ** attempt))
            else:
                raise

    if FALLBACK_MODEL:
        try:
            return call_model(FALLBACK_MODEL)
        except openai.RateLimitError as exc:
            last_error = exc
        except openai.APIStatusError as exc:
            if exc.status_code == 429:
                last_error = exc
            else:
                raise

    if last_error:
        raise last_error

    raise RuntimeError("Failed to get a response from the model.")


@app.post("/grammar-check")
def grammar_check(payload: GrammarRequest):
    if not payload.text.strip():
        raise HTTPException(status_code=400, detail="Text must not be empty.")

    prompt = build_prompt(payload.text)

    try:
        response = get_model_response(prompt)

        raw = response.output_text.strip()

        try:
            data = json.loads(raw)
        except json.JSONDecodeError:
            raise HTTPException(status_code=500, detail="Invalid JSON from model.")

        suggestions = data.get("suggestions")
        if not isinstance(suggestions, list):
            raise HTTPException(status_code=500, detail="Missing suggestions array.")

        return {"suggestions": suggestions}

    except openai.RateLimitError as exc:
        raise HTTPException(
            status_code=503,
            detail="Grammar service is temporarily rate-limited. Please try again shortly.",
        ) from exc
    except openai.APIStatusError as exc:
        if exc.status_code == 429:
            raise HTTPException(
                status_code=503,
                detail="Grammar service is temporarily rate-limited. Please try again shortly.",
            ) from exc
        raise HTTPException(status_code=500, detail=str(exc)) from exc
    except Exception as exc:
        raise HTTPException(status_code=500, detail=str(exc))


if __name__ == "__main__":
    import uvicorn

    uvicorn.run("app:app", host="0.0.0.0", port=8000, reload=True)
