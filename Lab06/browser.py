"""Show a single HTTP page using the WebKitGTK browser engine."""
import sys
import gi
gi.require_version("Gtk", "3.0")
gi.require_version("WebKit2", "4.1")
from gi.repository import Gtk, WebKit2

window = Gtk.Window(title="QA Lab06 — HTTP")
window.set_default_size(920, 520)
window.connect("destroy", Gtk.main_quit)
view = WebKit2.WebView.new_with_context(WebKit2.WebContext.new_ephemeral())
window.add(view)
window.show_all()
view.load_uri(sys.argv[1])
Gtk.main()
