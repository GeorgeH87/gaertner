"""Nach dem Web-Export: index.pck als Base64 in index.pck.js packen.

Der Artifact-Host liefert keine .pck-Dateien aus. Darum steckt das Spielpaket
in einer .js-Datei und wird per engine.preloadFile() direkt übergeben.
Aufruf: python3 tools/embed_pck.py build/web
"""
import base64, pathlib, sys

out = pathlib.Path(sys.argv[1])
pck = out / "index.pck"
(out / "index.pck.js").write_text("window.GODOT_PCK=\"" + base64.b64encode(pck.read_bytes()).decode() + "\";\n")
pck.unlink()

html = out / "index.html"
s = html.read_text()
s = s.replace('<script src="index.js"></script>', '<script src="index.js"></script>\n\t\t<script src="index.pck.js"></script>', 1)
helper = """
function startWithEmbeddedPck(override) {
	const bin = atob(window.GODOT_PCK);
	const pck = new Uint8Array(bin.length);
	for (let i = 0; i < bin.length; i++) pck[i] = bin.charCodeAt(i);
	engine.preloadFile(pck, 'index.pck');
	return engine.init('index').then(() => engine.start(Object.assign({}, override, { args: ['--main-pack', 'index.pck'] })));
}
"""
s = s.replace("const engine = new Engine(GODOT_CONFIG);", "const engine = new Engine(GODOT_CONFIG);\n" + helper, 1)
assert "engine.startGame({" in s
s = s.replace("engine.startGame({", "startWithEmbeddedPck({", 1)
s = s.replace('"index.pck":', '"index.pck.js":')
html.write_text(s)
print("ok")
