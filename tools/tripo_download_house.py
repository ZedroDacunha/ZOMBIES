#!/usr/bin/env python3
"""Gera uma casa fronteiriça 3D via API da Tripo e salva o GLB em assets/.

Uso:
    export TRIPO_API_KEY="tsk_..."
    python tools/tripo_download_house.py

Fluxo:
    1. POST /v3/generation/text-to-model  -> cria uma task, retorna task_id.
    2. Poll  GET /v3/tasks/{task_id}      -> aguarda status=success.
    3. GET   output.model_url             -> baixa o GLB para assets/buildings/.

A chave de API é lida da variável de ambiente TRIPO_API_KEY (nunca hardcode
no repositório). O host da Tripo (openapi.tripo3d.ai) não é alcançável
dentro do sandbox de CI — rode este script na sua máquina local.
"""

import os
import sys
import time
import json
import urllib.request
import urllib.error

API_BASE = "https://openapi.tripo3d.ai/v3"
MODEL = "v3.1-20260211"  # recomendado, melhor qualidade

# Prompt para a casa fronteiriça — fachada limpa, PBR, para jogo.
PROMPT = (
    "a frontier border house, single story, simple rectangular facade, "
    "weathered wooden walls, front porch with posts, a wooden door and "
    "small windows, muted earthy tones, PBR textures, game asset, "
    "centered, clean geometry"
)
NEGATIVE_PROMPT = "blurry, low quality, broken mesh, extra buildings, people, text"

# Destino do GLB no repositório.
OUT_DIR = os.path.join(os.path.dirname(__file__), "..", "assets", "buildings")
OUT_PATH = os.path.join(OUT_DIR, "frontier_house.glb")

POLL_INTERVAL = 10.0
POLL_MAX = 60  # até 10 minutos


def api_request(method: str, path: str, body: dict = None) -> dict:
    """Faz uma requisição HTTP à API da Tripo. Retorna o JSON parseado."""
    key = os.environ.get("TRIPO_API_KEY")
    if not key:
        print("ERRO: variável de ambiente TRIPO_API_KEY não definida.", file=sys.stderr)
        sys.exit(2)
    url = f"{API_BASE}{path}"
    data = None
    headers = {
        "Authorization": f"Bearer {key}",
        "Content-Type": "application/json",
    }
    if body is not None:
        data = json.dumps(body).encode("utf-8")
    req = urllib.request.Request(url, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=60) as resp:
            return json.loads(resp.read().decode("utf-8"))
    except urllib.error.HTTPError as e:
        detail = e.read().decode("utf-8", errors="replace")
        print(f"ERRO HTTP {e.code} em {method} {path}:\n{detail}", file=sys.stderr)
        sys.exit(1)
    except urllib.error.URLError as e:
        print(f"ERRO de rede em {method} {path}: {e}", file=sys.stderr)
        print("Verifique conexão com openapi.tripo3d.ai.", file=sys.stderr)
        sys.exit(1)


def create_task() -> str:
    """Cria a task de geração e retorna o task_id."""
    body = {
        "prompt": PROMPT,
        "negative_prompt": NEGATIVE_PROMPT,
        "model": MODEL,
        "texture": True,
        "pbr": True,
    }
    print(f"Criando task de geração (model={MODEL})...")
    result = api_request("POST", "/generation/text-to-model", body)
    code = result.get("code")
    if code != 0:
        msg = result.get("message", "erro desconhecido")
        print(f"API retornou erro (code={code}): {msg}", file=sys.stderr)
        sys.exit(1)
    task_id = result["data"]["task_id"]
    print(f"Task criada: {task_id}")
    return task_id


def poll_task(task_id: str) -> dict:
    """Polls a task até concluir. Retorna o campo output do resultado."""
    for i in range(POLL_MAX):
        result = api_request("GET", f"/tasks/{task_id}")
        code = result.get("code")
        if code != 0:
            msg = result.get("message", "erro desconhecido")
            print(f"API retornou erro (code={code}): {msg}", file=sys.stderr)
            sys.exit(1)
        data = result["data"]
        status = data.get("status")
        progress = data.get("progress", 0)
        print(f"  [{i+1}/{POLL_MAX}] status={status} progress={progress}%")
        if status == "success":
            return data.get("output", {})
        if status in ("failed", "cancelled"):
            print(f"Task {status}.", file=sys.stderr)
            sys.exit(1)
        time.sleep(POLL_INTERVAL)
    print("Timeout aguardando task.", file=sys.stderr)
    sys.exit(1)


def download_glb(model_url: str, out_path: str) -> None:
    """Baixa o GLB do model_url e salva em out_path."""
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    print(f"Baixando GLB de {model_url} ...")
    req = urllib.request.Request(model_url, method="GET")
    with urllib.request.urlopen(req, timeout=120) as resp, open(out_path, "wb") as f:
        f.write(resp.read())
    size = os.path.getsize(out_path)
    print(f"GLB salvo: {out_path} ({size/1024:.1f} KB)")


def main() -> None:
    task_id = create_task()
    output = poll_task(task_id)
    model_url = output.get("model_url")
    if not model_url:
        print("Erro: output não contém model_url.", file=sys.stderr)
        sys.exit(1)
    download_glb(model_url, OUT_PATH)
    print("Concluído. Agora o Godot pode carregar res://assets/buildings/frontier_house.glb")


if __name__ == "__main__":
    main()
