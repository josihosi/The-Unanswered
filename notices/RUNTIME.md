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

The fidelity branch's internal Windows x86_64 candidate uses Godot Engine
Standard 4.8 stable (official `6b1d9928d`), GL Compatibility and the byte-identical
official Windows release template. Its own BUILD.txt records the exact source,
engine/template and pack identities, isolated profile and verification limits.
The distribution carries the matching engine notices generated from that exact
engine version. This is separate from the historical Linux release above.
