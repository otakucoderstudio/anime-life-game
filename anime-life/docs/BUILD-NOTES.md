# Build notes

Small things that cost someone an hour once.

## `project.godot` shows up modified after an export, and nothing is wrong

Godot rewrites `project.godot` when it runs an export and drops any key whose value equals the engine default - for this project that is `display/window/size/viewport_width=1152`, `viewport_height=648` and `handheld/orientation=0`, all of which are Godot's defaults - so the file comes back shorter after every build with no setting actually lost (the runtime values are identical either way). Keep it out of commits; it is not a real change.

## Release builds

Branch from `release/apk-m5`, export with:

```
godot --path . --export-debug "Android" /path/to/anime-life.apk
```

Debug-signed, uploaded as a pre-release, sent by hand. Record the commit the build came from in the release notes, so the build can be matched to a tree afterwards.
