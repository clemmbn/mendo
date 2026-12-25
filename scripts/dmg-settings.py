# dmg-settings.py: layout of the .dmg window (positions, sizes, background), read by dmgbuild.
# release.sh runs it and passes two -D values: app (path of Mendo.app) and background (path of the
# picture drawn by dmg-background.swift).
# Constraint: Finder adds the path, status and tab bars of whoever opens the image, and they cover the
# bottom of the window. So the icons and the instruction stay in the top 290 points.

# dmgbuild provides "defines", the dictionary of the -D values.
app = defines["app"]  # noqa: F821
background = defines["background"]  # noqa: F821

format = "UDZO"
files = [app]
symlinks = {"Applications": "/Applications"}
# Shows Mendo's icon on the mounted disk, instead of the generic drive.
icon = app + "/Contents/Resources/AppIcon.icns"
hide_extension = ["Mendo.app"]

# Centers of the icons, from the top left. Keep equal to iconCenters in dmg-background.swift.
icon_locations = {"Mendo.app": (160, 176), "Applications": (440, 176)}
icon_size = 104
text_size = 13

# ((x, y), (width, height)). The width is windowWidth in dmg-background.swift. The height is 368 points
# of content plus the title bar, about 32 points.
window_rect = ((300, 300), (600, 400))
default_view = "icon-view"
show_toolbar = False
show_sidebar = False
show_status_bar = False
show_pathbar = False
show_tab_view = False
