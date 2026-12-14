#!/bin/bash
set -euo pipefail
cd -- "$(dirname -- "$(readlink -f -- "$0")")"
cuda_home=$(cat runtime/cuda-home)
case "$cuda_home" in /usr/local/cuda-12.8|/usr/local/cuda-13.0|/usr/local/cuda-13.1) ;; *) echo 'Invalid installed CUDA path' >&2; exit 1;; esac
export LD_LIBRARY_PATH="/usr/lib/wsl/lib:$cuda_home/targets/x86_64-linux/lib:${LD_LIBRARY_PATH:-}"
# Debian's packaged PTX JIT compiler can be older than the Windows driver and crashes CUDA,
# so the active WSL driver folder (the one sharing the libcuda loader) is searched first.
# The two paths are separate mounts of the same Windows file, so only the inode matches.
wsl_cuda_inode="$(stat -Lc %i /usr/lib/wsl/lib/libcuda.so.1 2>/dev/null || true)"
for wsl_loader in /usr/lib/wsl/drivers/nv*/libcuda_loader.so; do
    if [ -n "$wsl_cuda_inode" ] && [ "$(stat -Lc %i "$wsl_loader" 2>/dev/null || true)" = "$wsl_cuda_inode" ]; then
        export LD_LIBRARY_PATH="${wsl_loader%/*}:$LD_LIBRARY_PATH"
        break
    fi
done
# Keep GGUF extraction writable by the service user, separate from other runtimes.
export TMPDIR="$PWD/runtime/tmp"
mkdir -p "$TMPDIR"
exec ./runtime/audiocpp_server --config "$PWD/server.json"
