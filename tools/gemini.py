"""A painting from words through Google's Gemini API: looks, icons, logos. Not shipped.

    python tools/gemini.py --out DIR --prefix NAME --count 3 --aspect 1:1 --size 2K --prompt "..."
        [--model gemini-nano-banana-2.1] [--ref image.png ...]

The key is read from the GEMINI_API_KEY environment variable, which the owner
sets; it is never printed, logged or written anywhere. Each image is one
request (the API has no count); a failure prints the API's own message.
"""
import argparse
import base64
import io
import json
import os
import sys
import time
import urllib.error
import urllib.request

URL = "https://generativelanguage.googleapis.com/v1beta/interactions"


def images(node, out):
    """Every base64 image in a response, wherever the API put it."""
    if isinstance(node, dict):
        if node.get("type") == "image" and isinstance(node.get("data"), str):
            out.append(node["data"])
        for value in node.values():
            images(value, out)
    elif isinstance(node, list):
        for value in node:
            images(value, out)


def generate(key, model, prompt, size, refs, aspect="1:1"):
    parts = [{"type": "text", "text": prompt}]
    for path in refs:
        with io.open(path, "rb") as f:
            mime = "image/jpeg" if path.lower().endswith((".jpg", ".jpeg")) else "image/png"
            parts.append({"type": "image", "mime_type": mime, "data": base64.b64encode(f.read()).decode()})
    body = {"model": model, "input": parts,
            "response_format": {"type": "image", "mime_type": "image/jpeg", "aspect_ratio": aspect, "image_size": size}}
    req = urllib.request.Request(URL, data=json.dumps(body).encode(), method="POST", headers={
        "Content-Type": "application/json", "x-goog-api-key": key, "Api-Revision": "2026-05-20"})
    # A busy or slow answer is tried again, a little later each time; a refusal is not.
    err = None
    for wait in (0, 20, 45, 90, 150):
        if wait:
            time.sleep(wait)
        try:
            with urllib.request.urlopen(req, timeout=300) as r:
                return json.loads(r.read().decode()), None
        except urllib.error.HTTPError as e:
            err = "HTTP %d: %s" % (e.code, e.read().decode(errors="replace")[:1500])
            if e.code not in (429, 500, 502, 503, 504):
                return None, err
        except Exception as e:  # network, timeout
            err = "%s: %s" % (type(e).__name__, e)
    return None, err


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--prompt", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--prefix", default="art")
    ap.add_argument("--count", type=int, default=1)
    ap.add_argument("--model", default="gemini-nano-banana-2.1")
    ap.add_argument("--size", default="1K")
    ap.add_argument("--ref", action="append", default=[])
    ap.add_argument("--aspect", default="1:1")
    a = ap.parse_args()
    key = os.environ.get("GEMINI_API_KEY")
    if not key:
        print("GEMINI_API_KEY is not set in this environment")
        return 2
    os.makedirs(a.out, exist_ok=True)
    made = 0
    for i in range(1, a.count + 1):
        answer, err = generate(key, a.model, a.prompt, a.size, a.ref, a.aspect)
        if err:
            print("%s-%02d: %s" % (a.prefix, i, err))
            if "HTTP 4" in err:
                return 1
            continue
        found = []
        images(answer, found)
        if not found:
            print("%s-%02d: no image in the answer: %s" % (a.prefix, i, json.dumps(answer)[:600]))
            continue
        path = os.path.join(a.out, "%s-%02d.jpg" % (a.prefix, i))
        with io.open(path, "wb") as f:
            f.write(base64.b64decode(found[0]))
        made += 1
        print(path, flush=True)
    return 0 if made else 1


if __name__ == "__main__":
    sys.exit(main())
