Reviewed OpenMW 0.51.0 native MyGUI source snapshot

Engine revision: f4bec41444214a7903bebd178389ca22ca13f646
Copied read-only from the installed engine resources/vfs/mygui.
The source files are byte-identical; manifest.json records their SHA-256.
License and attribution (relative to this directory):
../../../optional/requiem_ui/licenses/OpenMW_NOTICE.txt

These XML files are the editable, offline baseline for
python3 tools/build_requiem_native_theme.py. Use --check to detect stale output.
Presentation values come from balance_config.lua uiPresentation/nativeTheme.
The dialogue output uses current core Requiem layout to preserve hiding/clipping.
No game texture pixels are stored here: manifest dimensions only preserve sizes.
The registered_resources name catalog supports static resolution without an
installed engine and is not a runtime resource registry.
