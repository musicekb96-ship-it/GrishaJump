#!/usr/bin/env python3
"""Generate and rig the Grisha hero through Tripo v3. Requires TRIPO_API_KEY."""
import argparse, json, os, sys, time
from pathlib import Path
import requests

BASE = "https://openapi.tripo3d.ai/v3"
KEY = os.environ.get("TRIPO_API_KEY")
if not KEY:
    sys.exit("Missing TRIPO_API_KEY environment variable.")
HEADERS = {"Authorization": f"Bearer {KEY}", "Content-Type": "application/json"}

def request(method, path, payload=None):
    response = requests.request(method, BASE + path, headers=HEADERS, json=payload, timeout=90)
    try:
        body = response.json()
    except ValueError:
        response.raise_for_status()
        raise RuntimeError(f"Non-JSON response from {path}")
    if not response.ok or body.get("code", 0) != 0:
        raise RuntimeError(f"Tripo API error at {path}: HTTP {response.status_code}: {body}")
    return body.get("data", body)

def wait(task_id, label, timeout=1800):
    started = time.time()
    while time.time() - started < timeout:
        task = request("GET", f"/tasks/{task_id}")
        status = task.get("status")
        print(f"{label}: {status} {task.get('progress', 0)}%", flush=True)
        if status == "success":
            return task
        if status in ("failed", "cancelled", "banned"):
            raise RuntimeError(f"{label} failed: {json.dumps(task, ensure_ascii=False)}")
        time.sleep(2)
    raise TimeoutError(f"{label} timed out: {task_id}")

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--image-url", required=True, help="Public HTTPS URL to the approved Grisha concept")
    parser.add_argument("--out", default="godot/assets/characters/generated")
    args = parser.parse_args()
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)

    # P1 is selected for predictable game-oriented topology and an explicit triangle budget.
    created = request("POST", "/generation/image-to-model", {
        "url": args.image_url,
        "model": "P1-20260311",
        "face_limit": 10000,
        "texture": True,
        "pbr": True
    })
    generated = wait(created["task_id"], "image-to-model")
    generated_output = generated.get("output", {})
    model_url = generated_output.get("model_url")
    if not model_url:
        raise RuntimeError(f"Generation succeeded but returned no model_url: {generated_output}")
    (out / "generation_result.json").write_text(json.dumps(generated, indent=2), encoding="utf-8")
    model_bytes = requests.get(model_url, timeout=180).content
    if not model_bytes.startswith(b"glTF"):
        raise RuntimeError("Downloaded generation result is not a binary GLB")
    (out / "grisha_generated.glb").write_bytes(model_bytes)
    print("Saved generated GLB; running rig-check.", flush=True)

    check = request("POST", "/animations/rig-check", {"input": created["task_id"]})
    checked = wait(check["task_id"], "rig-check")
    rig_info = checked.get("output", {})
    if not rig_info.get("riggable", False):
        raise RuntimeError(f"Tripo reports this character is not riggable: {rig_info}")
    rig_type = rig_info.get("rig_type", "biped")

    rig = request("POST", "/animations/rig", {
        "input": created["task_id"],
        "rig_type": rig_type,
        "spec": "tripo",
        "model": "v3.0-20260909"
    })
    rigged = wait(rig["task_id"], "auto-rig")
    rigged_url = rigged.get("output", {}).get("model_url")
    if rigged_url:
        rigged_bytes = requests.get(rigged_url, timeout=180).content
        if not rigged_bytes.startswith(b"glTF"):
            raise RuntimeError("Rigged output is not a binary GLB")
        (out / "grisha_rigged.glb").write_bytes(rigged_bytes)

    animation = request("POST", "/animations/retarget", {
        "input": rig["task_id"],
        "animations": ["preset:walk", "preset:run", "preset:idle"]
    })
    animated = wait(animation["task_id"], "retarget")
    (out / "animation_result.json").write_text(json.dumps(animated, indent=2), encoding="utf-8")
    urls = animated.get("output", {}).get("model_urls", [])
    for index, url in enumerate(urls):
        data = requests.get(url, timeout=180).content
        if not data.startswith(b"glTF"):
            raise RuntimeError(f"Animation output {index} is not a binary GLB")
        (out / f"grisha_animation_{index+1}.glb").write_bytes(data)
    print(f"Pipeline complete. Generated model, rig and {len(urls)} animation GLBs saved to {out}", flush=True)

if __name__ == "__main__":
    main()
