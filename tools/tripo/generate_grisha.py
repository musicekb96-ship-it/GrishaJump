#!/usr/bin/env python3
"""Generate Grisha from a local image or public URL via Tripo v3."""
import argparse, json, os, sys, time
from pathlib import Path
import requests

BASE = "https://openapi.tripo3d.ai/v3"
KEY = os.environ.get("TRIPO_API_KEY")
if not KEY:
    sys.exit("Missing TRIPO_API_KEY environment variable.")
AUTH = {"Authorization": f"Bearer {KEY}"}
JSON_HEADERS = {**AUTH, "Content-Type": "application/json"}

def api(method, path, payload=None, files=None):
    headers = AUTH if files is not None else JSON_HEADERS
    response = requests.request(method, BASE + path, headers=headers,
                                json=payload if files is None else None,
                                files=files, timeout=180)
    try:
        body = response.json()
    except ValueError:
        response.raise_for_status()
        raise RuntimeError(f"Tripo returned a non-JSON response for {path}")
    if not response.ok or body.get("code", 0) != 0:
        raise RuntimeError(f"Tripo API error {path}: HTTP {response.status_code}: {body}")
    return body.get("data", body)

def upload_image(path):
    path = Path(path)
    if not path.is_file():
        raise FileNotFoundError(path)
    if path.stat().st_size > 20 * 1024 * 1024:
        raise ValueError("Tripo image upload limit is 20 MB.")
    with path.open("rb") as stream:
        result = api("POST", "/files", files={"file": (path.name, stream, "image/jpeg" if path.suffix.lower() in (".jpg", ".jpeg") else "image/png")})
    token = result.get("file_token")
    if not token:
        raise RuntimeError(f"Upload returned no file_token: {result}")
    print("Image uploaded to Tripo successfully.", flush=True)
    return token

def wait(task_id, label, timeout=1800):
    started = time.time()
    while time.time() - started < timeout:
        task = api("GET", f"/tasks/{task_id}")
        status = task.get("status")
        print(f"{label}: {status} {task.get('progress', 0)}%", flush=True)
        if status == "success":
            return task
        if status in ("failed", "cancelled", "banned"):
            raise RuntimeError(f"{label} failed: {json.dumps(task, ensure_ascii=False)}")
        time.sleep(2)
    raise TimeoutError(f"{label} timed out: {task_id}")

def download_glb(url, path):
    response = requests.get(url, timeout=180)
    response.raise_for_status()
    data = response.content
    if not data.startswith(b"glTF"):
        raise RuntimeError(f"Expected binary GLB from {url}")
    Path(path).write_bytes(data)

def main():
    parser = argparse.ArgumentParser()
    source = parser.add_mutually_exclusive_group(required=True)
    source.add_argument("--image", help="Local JPEG/PNG file; uploaded privately to Tripo API")
    source.add_argument("--image-url", help="Public direct HTTPS image URL")
    parser.add_argument("--out", default="godot/assets/characters/generated")
    args = parser.parse_args()
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)

    image_input = upload_image(args.image) if args.image else args.image_url
    created = api("POST", "/generation/image-to-model", {
        "input": image_input,
        "model": "P2-20260801",
        "face_limit": 10000,
        "quad": True,
        "texture": True,
        "pbr": True,
        "enable_image_autofix": True
    })
    generated = wait(created["task_id"], "image-to-model")
    model_url = generated.get("output", {}).get("model_url")
    if not model_url:
        raise RuntimeError(f"Generation succeeded but no model_url: {generated.get('output')}")
    (out / "generation_result.json").write_text(json.dumps(generated, indent=2), encoding="utf-8")
    download_glb(model_url, out / "grisha_generated.glb")

    check = api("POST", "/animations/rig-check", {"input": created["task_id"]})
    checked = wait(check["task_id"], "rig-check")
    rig_info = checked.get("output", {})
    if not rig_info.get("riggable") or rig_info.get("rig_type") != "biped":
        raise RuntimeError(f"Grisha needs a riggable biped model; Tripo returned: {rig_info}")

    rig = api("POST", "/animations/rig", {
        "input": created["task_id"],
        "model": "v3.0-20260909",
        "rig_type": "biped",
        "spec": "tripo",
        "out_format": "glb"
    })
    rigged = wait(rig["task_id"], "auto-rig")
    rigged_url = rigged.get("output", {}).get("model_url")
    if not rigged_url:
        raise RuntimeError(f"Rig task returned no model_url: {rigged.get('output')}")
    download_glb(rigged_url, out / "grisha_rigged.glb")

    for index, animation_name in enumerate(("preset:idle", "preset:walk", "preset:run"), start=1):
        task = api("POST", "/animations/retarget", {
            "input": rig["task_id"],
            "animation": animation_name,
            "out_format": "glb",
            "export_with_geometry": True,
            "animate_in_place": True
        })
        result = wait(task["task_id"], f"retarget {animation_name}")
        url = result.get("output", {}).get("model_url")
        if not url:
            raise RuntimeError(f"{animation_name} returned no model_url: {result.get('output')}")
        download_glb(url, out / f"grisha_{animation_name.split(':')[-1]}.glb")
    print(f"Done. GLB files saved to {out}. Review them before replacing the in-game character.", flush=True)

if __name__ == "__main__":
    main()
