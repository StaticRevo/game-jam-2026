# game-jam-2026
A collaborative 2D game developed using Godot 4 for a 36-hour game jam.

## Explore the game with Graphify

From the repository root, run:

```sh
uv run --script tools/build_graphify.py
```

Open `graphify-out/graph.html` to explore the dependency map or read
`graphify-out/GRAPH_REPORT.md` for its summary. If Graphify 0.9.108 is already
installed in a Python environment, that environment's `python tools/build_graphify.py`
also works.

The adapter maps Godot scripts, scenes, shaders, resources, and methods using
explicit `res://` references, scene UIDs, named GDScript classes, and direct
same-script calls. It excludes art and backup levels. Rerun the command above
after changing scenes or scripts.

See the [game improvement review](docs/game-improvement-review.md) for the
findings from the first scan and the Godot test run.
