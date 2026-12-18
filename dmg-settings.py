# Layout of the StreamFM.dmg window, read by dmgbuild (see .github/workflows/dmg.yml).
app = "dist/StreamFM.app"

files = [app]
symlinks = {"Applications": "/Applications"}
icon = app + "/Contents/Resources/AppIcon.icns"   # icon of the mounted disk
hide_extensions = ["StreamFM.app"]

format = defines.get("format", "UDZO")
background = defines.get("background", "build/background.tiff")   # art/background.png plus its @2x version

window_rect = ((200, 140), (660, 400))
default_view = "icon-view"
show_status_bar = False
show_tab_view = False
show_toolbar = False
show_pathbar = False
show_sidebar = False

icon_size = 150
text_size = 14
icon_locations = {
    "StreamFM.app": (170, 196),
    "Applications": (490, 196),
}
