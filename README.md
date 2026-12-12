# Gärtner & Metzger (Godot 4.8)

Top-down Farm-Spiel: Du bist Gärtner und Metzger. Karotten (5 s), Kürbisse (15 s) und
Zuckerrüben (20 s) pflanzen, ernten, am Markt verkaufen. Mit dem Geld: Erntemaschine,
Pflanzmaschine, Helfer-Gärtner, mehr Beete, Werkzeuge (Gummistiefel, Gießkanne, Sichel)
und die Schlachtstätte mit Messer und Fleischwolf. Ressourcen: Geld, Pflanzen, Fleisch, Zucker.

- `main.gd` – gesamte Spiellogik, Zeichnung und Oberfläche
- `tests/test_logic.gd` – Logiktest: `godot --headless --script tests/test_logic.gd`
- `tools/embed_pck.py` – packt nach dem Export `index.pck` in `index.pck.js`
  (der Claude-Artifact-Host liefert keine .pck-Dateien aus)

## Web-Export

```
godot --headless --import
godot --headless --export-release "Web" build/web/index.html
python3 tools/embed_pck.py build/web
```

Export ohne Threads (`variant/thread_support=false`), damit es ohne
Cross-Origin-Isolation-Header läuft. Schrift: Fredoka (SIL OFL, `fonts/OFL.txt`).
