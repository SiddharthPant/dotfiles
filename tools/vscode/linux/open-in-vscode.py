from gi.repository import Gio, GObject, Nautilus


class OpenFilesInVSCode(GObject.GObject, Nautilus.MenuProvider):
    def get_file_items(self, files):
        # nautilus-code already handles folders and the current directory.
        if not files or any(file.is_directory() for file in files):
            return []

        locations = [file.get_location() for file in files]
        if not all(location.is_native() for location in locations):
            return []

        app = Gio.DesktopAppInfo.new("com.microsoft.VSCode.desktop")
        if not app:
            return []

        item = Nautilus.MenuItem(
            name="VSCode::OpenFiles", label="Open in VS Code", icon="vscode"
        )
        item.connect("activate", lambda _: app.launch(locations, None))
        return [item]
