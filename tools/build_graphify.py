# /// script
# requires-python = ">=3.11"
# dependencies = ["graphifyy==0.9.108"]
# ///
"""Build a local Graphify dependency map for the Godot project."""

import os
import re
import subprocess
import sys
from pathlib import Path

from graphify.build import build_from_json
from graphify.export import to_json


REPOSITORY = Path(__file__).resolve().parents[1]
PROJECT = REPOSITORY / "game-jam-2026"
OUTPUT = REPOSITORY / "graphify-out"
SOURCE_TYPES = {".gd", ".gdshader", ".tscn", ".tres"}
RESOURCE_REFERENCE = re.compile(r'"((?:res|uid)://[^"\r\n]+)"')
CLASS_DECLARATION = re.compile(r"^class_name\s+(\w+)", re.MULTILINE)
CLASS_REFERENCE = re.compile(r"\b([A-Z]\w*)\s*\.|^\s*extends\s+([A-Z]\w*)\b")
RESOURCE_UID = re.compile(r'\buid="(uid://[^"]+)"')
METHOD_DECLARATION = re.compile(r"^(?:static\s+)?func\s+(\w+)\s*\(")
LOCAL_CALL = re.compile(r"(?<![\w.])(\w+)\s*\(")
STRINGS_AND_COMMENTS = re.compile(r'''"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|\#.*''')


def source_files():
    paths = subprocess.check_output(
        ["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard",
         "--", "project.godot", "scripts", "scenes", "ui", "tests"],
        cwd=PROJECT,
    ).decode("utf-8")
    files = {}
    for relative in sorted(set(paths.split("\0"))):
        path = PROJECT / relative
        if (relative == "project.godot" or path.suffix in SOURCE_TYPES) and path.is_file():
            files[relative] = path.read_text(encoding="utf-8-sig")
    return files


def reference_targets(relative, line, classes, uids):
    line = line.lstrip()
    if line.startswith(("#", ";", "[gd_scene", "[gd_resource")):
        return

    for reference in RESOURCE_REFERENCE.findall(line):
        if reference.startswith("uid://"):
            target = uids.get(reference)
        else:
            target = reference.removeprefix("res://")
        if target is not None and target != relative:
            relation = "inherits" if line.startswith("extends ") else "references"
            yield target, relation

    if relative.endswith(".gd"):
        for match in CLASS_REFERENCE.finditer(line):
            target = classes.get(match[1] or match[2])
            if target is not None and target != relative:
                yield target, "inherits" if match[2] else "uses"


def extract():
    files = source_files()
    ids = {relative: f"{PROJECT.name}/{relative}" for relative in files}
    classes, uids = {}, {}
    nodes, edges = [], {}
    methods = {}

    def add_node(node_id, label, source, number):
        nodes.append({
            "id": node_id,
            "label": label,
            "file_type": "code",
            "source_file": source,
            "source_location": f"L{number}",
        })

    def add_edge(source, target, relation, file_id, number):
        edges.setdefault((source, target, relation), {
            "source": source,
            "target": target,
            "relation": relation,
            "confidence": "EXTRACTED",
            "confidence_score": 1.0,
            "source_file": file_id,
            "source_location": f"L{number}",
        })

    for relative, content in files.items():
        path = Path(relative)
        entry = ids[relative]
        add_node(entry, path.name, entry, 1)
        if path.suffix == ".gd":
            if match := CLASS_DECLARATION.search(content):
                classes[match[1]] = relative
            methods[relative] = {}
            for number, line in enumerate(content.splitlines(), start=1):
                if match := METHOD_DECLARATION.match(line):
                    name = match[1]
                    method_id = methods[relative][name] = f"{entry}::{name}"
                    add_node(method_id, f"{path.stem}.{name}()", entry, number)
                    add_edge(entry, method_id, "defines", entry, number)
        elif path.suffix in {".tscn", ".tres"}:
            if match := RESOURCE_UID.search(content.split("\n", 1)[0]):
                uids[match[1]] = relative

    for relative, content in files.items():
        entry = ids[relative]
        script_methods = methods.get(relative, {})
        method = None
        for number, line in enumerate(content.splitlines(), start=1):
            declaration = METHOD_DECLARATION.match(line)
            if declaration:
                method = script_methods.get(declaration[1])
            elif line and not line[0].isspace() and not line.startswith("#"):
                method = None

            for target, relation in reference_targets(relative, line, classes, uids):
                if target in ids:
                    add_edge(entry, ids[target], relation, entry, number)
                    if method:
                        add_edge(method, ids[target], relation, entry, number)

            if method and not declaration:
                code = STRINGS_AND_COMMENTS.sub("", line)
                for name in LOCAL_CALL.findall(code):
                    if name in script_methods:
                        add_edge(method, script_methods[name], "calls", entry, number)
    return {"nodes": nodes, "edges": list(edges.values())}


def main():
    graph = build_from_json(extract(), directed=True, dedup=False, root=REPOSITORY)
    if not graph.has_node(f"{PROJECT.name}/project.godot") or not graph.number_of_edges():
        raise SystemExit("Godot sources were not indexed. Run from a checkout of the game.")
    OUTPUT.mkdir(exist_ok=True)
    graph_path = OUTPUT / "graph.json"
    to_json(graph, {}, str(graph_path), force=True)
    print(f"Indexed {graph.number_of_nodes()} Godot file and method nodes "
          f"with {graph.number_of_edges()} connections.", flush=True)
    subprocess.run(
        [sys.executable, "-m", "graphify", "cluster-only", str(REPOSITORY),
         "--graph", str(graph_path), "--no-label", "--backend=none"],
        cwd=REPOSITORY,
        env={**os.environ, "GRAPHIFY_BACKEND": "none", "GRAPHIFY_QUERY_LOG_DISABLE": "1",
             "PYTHONUTF8": "1"},
        check=True,
    )
    report = OUTPUT / "GRAPH_REPORT.md"
    report_text = report.read_text(encoding="utf-8")
    report.write_text(
        report_text.replace("`graphify update .`", "`uv run --script tools/build_graphify.py`"),
        encoding="utf-8",
    )


if __name__ == "__main__":
    main()
