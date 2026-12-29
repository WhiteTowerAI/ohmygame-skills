"""Register the local river and slopes with the Atlantic snow and ice maps."""
import argparse
import json
from bake_wonders import ATLANTIC, seasons

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("district", nargs="?", default="alder_brook", choices=("alder_brook", "willow_vale"))
    site = ATLANTIC.parent / parser.parse_args().district
    plates = json.loads((site / "profile.json").read_text())["plates"]
    previous = [site.parent / name for name in ("fjord", "iberia", "wonders", "andes", "amazon")]
    if site.name == "willow_vale":
        previous.append(site.parent / "alder_brook")
    seasons(plates, "0123", site, previous)
