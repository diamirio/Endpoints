#!/usr/bin/env python3
"""Checks the documentation against its target.

Run it after the documentation build, with the site folder as argument:

    python3 Scripts/check-docs.py --site .build/site

It fails when:

- a public type has no Reference entry, or an entry names no public type;
- a Reference entry has no link to Learn;
- an article names a public type in single backticks instead of linking to it;
- an article has a fenced code block, because every example is a compiled snippet;
- the list of published URLs differs from Scripts/docs-urls.txt.

The cross-link check sees single-word type names only. A wrong member name is caught by the
documentation build, which runs with --warnings-as-errors and fails on a link that does not resolve.

Run it with --write to update the URL list after a page or a heading changes.
Commit the diff. A URL that leaves the list needs a redirect or an alias.
"""
import argparse
import glob
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
URL_LIST = os.path.join(ROOT, "Scripts", "docs-urls.txt")
MODULES = {
    "Endpoints": "Sources/Endpoints/Endpoints.docc",
    "EndpointsTesting": "Sources/EndpointsTesting/EndpointsTesting.docc",
}


def load(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def public_types(site, module):
    folder = os.path.join(site, "data", "documentation", module.lower())
    names = set()
    for path in glob.glob(os.path.join(folder, "*.json")):
        meta = load(path)["metadata"]
        if meta.get("role") == "symbol":
            names.add(meta["title"])
    return names


def entries(module):
    names = {}
    for path in glob.glob(os.path.join(ROOT, MODULES[module], "Reference", "*.md")):
        text = open(path, encoding="utf-8").read()
        match = re.match(r"# ``(\w+)``", text)
        names[match.group(1) if match else os.path.basename(path)] = (path, text)
    return names


def anchors(node, found):
    if isinstance(node, dict):
        if node.get("type") == "heading" and "anchor" in node:
            found.add(node["anchor"])
        for value in node.values():
            anchors(value, found)
    elif isinstance(node, list):
        for value in node:
            anchors(value, found)


def published_urls(site):
    base = os.path.join(site, "data")
    urls = set()
    for path in glob.glob(os.path.join(base, "documentation", "**", "*.json"), recursive=True):
        route = "/" + os.path.relpath(path, base)[: -len(".json")]
        urls.add(route)
        found = set()
        anchors(load(path), found)
        urls.update(f"{route}#{anchor}" for anchor in found)
    return urls


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--site", required=True)
    parser.add_argument("--write", action="store_true")
    args = parser.parse_args()
    errors = []

    exports = set()
    for module in MODULES:
        types = public_types(args.site, module)
        exports |= types
        found = entries(module)
        for name in sorted(types - set(found)):
            errors.append(f"coverage: {module}.{name} has no Reference entry")
        for name in sorted(set(found) - types):
            errors.append(f"coverage: the entry {name} names no public type of {module}")
        for name, (path, text) in sorted(found.items()):
            if "<doc:" not in text:
                errors.append(f"learn link: the entry {name} has no link to Learn")

    for module, catalog in MODULES.items():
        for path in sorted(glob.glob(os.path.join(ROOT, catalog, "**", "*.md"), recursive=True)):
            rel = os.path.relpath(path, ROOT)
            for number, line in enumerate(open(path, encoding="utf-8"), 1):
                if line.lstrip().startswith("```"):
                    errors.append(f"example: {rel}:{number} has a code block. Use a @Snippet")
                prose = re.sub(r"``[^`]+``", "", line)
                for name in re.findall(r"(?<!`)`(\w+)`(?!`)", prose):
                    if name in exports:
                        errors.append(f"cross-link: {rel}:{number} names {name} in single backticks. Link it with double backticks")

    urls = published_urls(args.site)
    if args.write:
        with open(URL_LIST, "w", encoding="utf-8") as f:
            f.write("\n".join(sorted(urls)) + "\n")
        print(f"wrote {len(urls)} URLs to {os.path.relpath(URL_LIST, ROOT)}")
    else:
        committed = set(open(URL_LIST, encoding="utf-8").read().split()) if os.path.exists(URL_LIST) else set()
        for url in sorted(committed - urls):
            errors.append(f"redirect: {url} left the site. Add a redirect or an alias, then run with --write")
        for url in sorted(urls - committed):
            errors.append(f"url list: {url} is new. Run with --write and commit the list")

    for error in errors:
        print(error)
    print(f"{len(errors)} problem(s)")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
