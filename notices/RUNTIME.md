# Runtime and build dependencies

The Linux x86_64 release uses Godot Engine Standard 4.7.2 stable (official
`ed1daf0bf`), the Compatibility renderer and the unmodified official Linux
release template. The [official distribution](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable)
is produced by the Godot Engine contributors. The engine uses the
[MIT license](https://godotengine.org/license/). Redistribution requires carrying
its license and the applicable third-party notices. The export includes
`notices/Godot.txt` with the license, copyrights, component list and third-party
license texts obtained directly from the matching engine.

No native extensions or additional game libraries are shipped. Git, Bash,
coreutils, tar, zip and unzip are build tools only. Python 3 is used only for
a preflight check on the optional developer verification command. No build
tool is required to play an extracted release.
