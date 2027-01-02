#!/usr/bin/env python3
"""Add only parotta sites to existing generated city props; idempotent, no other props moved."""
import json
from place_city_props import OUT, load, add_parotta_shops

def main():
    data = json.loads(OUT.read_text())
    props = [p for p in data["props"] if p["model"] != "parotta_stall"]
    manifest, blds, segs, areas = load()
    add_parotta_shops(manifest, blds, segs, areas, props)
    variants = {p["parotta_variant"] for p in props if p["model"] == "parotta_stall"}
    if variants != {0, 1, 2}:
        raise SystemExit("Not all three parotta footprints fit current world data")
    data["props"] = props
    OUT.write_text(json.dumps(data, indent=1))
    print("Generated",sum(p["model"]=="parotta_stall" for p in props),"parotta sites")

if __name__ == "__main__":
    main()
