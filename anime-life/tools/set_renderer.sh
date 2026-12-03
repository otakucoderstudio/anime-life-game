#!/bin/sh
# Switch the Android renderer in project.godot. Usage: tools/set_renderer.sh mobile|compat   (default in the repo: compat = gl_compatibility)
# mobile = Forward Mobile (Vulkan): SSAO, HDR glow, filmic tonemap on the Ultra tier (world/main.gd _apply_look). compat = the safe default. Revert: run it with compat, or git checkout project.godot.
cd "$(dirname "$0")/.." || exit 1
case "$1" in
  mobile) m=mobile ;;
  compat) m=gl_compatibility ;;
  *) echo "usage: $0 mobile|compat"; exit 1 ;;
esac
sed -i "s|^renderer/rendering_method.mobile=.*|renderer/rendering_method.mobile=\"$m\"|" project.godot
sed -i "s|^renderer/rendering_method=.*|renderer/rendering_method=\"$m\"|" project.godot
grep -n "^renderer/rendering_method" project.godot
