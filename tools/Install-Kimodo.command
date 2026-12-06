#!/bin/bash
set -euo pipefail

project="$(cd "$(dirname "$0")/.." && pwd)"
runtime="${KIMODO_RUNTIME:-$HOME/Code/kimodo-runtime}"
export PATH="/opt/homebrew/bin:$PATH"
mkdir -p "$runtime"

install_runtime() {
    trap 'echo "Установка остановилась на строке $LINENO. Журнал: $runtime/install.log" >&2' ERR

    python311=
    for candidate in /opt/homebrew/opt/python@3.11/bin/python3.11 \
        /Applications/Blender.app/Contents/Resources/*/python/bin/python3.11; do
        if [[ -x "$candidate" ]] && "$candidate" -I -c 'import ensurepip, plistlib, ssl' 2>/dev/null; then
            python311="$candidate"
            break
        fi
    done
    if [[ -z "$python311" ]]; then
        brew install uv
        export UV_PYTHON_INSTALL_DIR="$runtime/python"
        uv python install 3.11
        python311="$(uv python find --managed-python 3.11)"
    fi
    echo "Python: $python311"
    "$python311" -m venv "$runtime/venv"
    export PATH="$runtime/venv/bin:$PATH"
    py="$runtime/venv/bin/python"
    "$py" -m pip install -r "$project/docs/assets/furniture_motion_sources_20261119/environment.txt"

    checkout() {
        local url="$1" directory="$2" revision="$3"
        if [[ ! -d "$directory/.git" ]]; then
            git clone --no-checkout "$url" "$directory"
        fi
        git -C "$directory" checkout --detach "$revision"
    }

    checkout https://github.com/nv-tlabs/kimodo.git "$runtime/kimodo" e1c219c99b4b94ba48be1fb6a1cbc64ecee4c954
    export CHECKPOINT_DIR="$runtime/checkpoints"
    export HF_HOME="$runtime/huggingface"
    export PYTORCH_ENABLE_MPS_FALLBACK=1
    model=Kimodo-SOMA-RP-v1.2
    hf download "nvidia/$model" --revision 0e3c89024d896064b6851201373f7834784a386b \
        --local-dir "$CHECKPOINT_DIR/$model"

    generate=("$py" "$project/tools/kimodo_motion_study.py" --kimodo-root "$runtime/kimodo" --device mps)
    HF_HUB_OFFLINE=1 "${generate[@]}" --constraints-only --duration 1.6 \
        --constraints "$project/docs/assets/boxing_idle_20261205/kimodo_trial/constraints.json" \
        --output "$runtime/boxing-test"

    checkout https://github.com/localai-org/kimodo.cpp.git "$runtime/kimodo.cpp" 75ed52d2d3ec767a9bac79d11060b65d99f61a89
    git -C "$runtime/kimodo.cpp" submodule update --init --recursive
    cmake -S "$runtime/kimodo.cpp" -B "$runtime/cpp-build" -DCMAKE_BUILD_TYPE=Release \
        -DKIMODO_BUILD_TESTS=OFF -DKIMODO_ENABLE_VULKAN=OFF -DGGML_METAL=OFF -DGGML_OPENMP=OFF
    cmake --build "$runtime/cpp-build" --target kmd-encode --parallel 4
    weights=Llama-3-Kimodo-Q4_K_M.gguf
    hf download LocalAI-io/Llama-3-Kimodo-GGML "$weights" tokenizer.gguf \
        --revision f583f3ee2b093f6d9ec524463b4152622abf11a6 --local-dir "$runtime/native-text"
    HF_HUB_OFFLINE=1 "${generate[@]}" --encoder "$runtime/cpp-build/kmd-encode" \
        --text-weights "$runtime/native-text/$weights" --duration 4 \
        --prompt "A standing person hunches forward slightly, holding their abdomen with one hand." \
        --output "$runtime/low-health-test"
    printf '\nГенерация завершена. Анимация: %s\n' "$runtime/low-health-test/motion.bvh"
}

install_runtime 2>&1 | tee -a "$runtime/install.log"
