#!/bin/bash
# Compiles src/repel.frag into components/repel.frag.qsb, the form Qt
# Quick's ShaderEffect loads. The .qsb is committed, like bin/cursor-tracker,
# so installing the shell needs no shader tools. Run it after editing the
# shader, from anywhere in the repository; qsb comes with qt6-shadertools.
#
# One file carries the shader for every renderer Qt Quick may pick: SPIR-V
# for Vulkan, GLSL for OpenGL and OpenGL ES.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
qsb="${QSB:-/usr/lib/qt6/bin/qsb}"
[ -x "$qsb" ] || qsb="$(command -v qsb)"
"$qsb" --glsl "100 es,120,150,300 es,330" -o "$root/components/repel.frag.qsb" "$root/src/repel.frag"
echo "built components/repel.frag.qsb"
