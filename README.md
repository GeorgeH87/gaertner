# Gärtner & Metzger (Godot 4.8)

3D-Farm-Spiel (Gras-, Wasser- und Laub-Shader, Partikel, Schatten) mit Kamera von schräg oben, die dem Gärtner folgt (Welt: 36 × 24 Felder). Du bist Gärtner und Metzger. Karotten (5 s), Kürbisse (15 s) und
Zuckerrüben (20 s) pflanzen, ernten, am Markt verkaufen. Mit dem Geld: Erntemaschine,
Pflanzmaschine, Helfer-Gärtner, mehr Beete, Werkzeuge (Gummistiefel, Gießkanne, Sichel)
und die Schlachtstätte mit Messer und Fleischwolf. Ressourcen: Geld, Pflanzen, Fleisch, Zucker.

- `main.gd` – Spiellogik, 3D-Welt, Steuerung (Bildschirm-Joystick, Gamepad, Maus, Tastatur) und Oberfläche
- `shaders/` – Boden, Gras, Wasser, Laub, Holz/Dachziegel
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

## Android-APK

`.github/workflows/android.yml` baut bei jedem Push auf `main` eine APK (Debug-signiert,
zum Testen auf dem eigenen Handy). Sie liegt im Actions-Lauf unter „Artifacts“ als
`gaertner-apk`. Ein Tag wie `v0.4` hängt die APK zusätzlich an ein GitHub-Release.
Auf dem Handy: Zwei Finger gehen gleichzeitig (Joystick halten und „Benutzen“ tippen).
