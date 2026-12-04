#!/bin/sh
# Converts the renders from tests/loading_art.tscn into textures/loading/<id>.jpg.
D="$HOME/.local/share/godot/app_userdata/Tank Arena"
for f in "$D"/loading_*.png; do
	id=$(basename "$f" .png | sed 's/^loading_//')
	python3 -c "from PIL import Image; Image.open('$f').convert('RGB').save('textures/loading/$id.jpg', quality=86)"
done
