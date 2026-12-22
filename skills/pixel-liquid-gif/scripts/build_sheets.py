"""Build 10x10 visual atlas PNG, 2x50 QA sheets, interactive HTML gallery, and catalog.md."""

import argparse
import json
import os
from PIL import Image, ImageDraw

CAT_ZH = {
    "nature":   "纯净水域与自然",
    "coffee":   "咖啡与热饮",
    "tea":      "茶饮与奶茶",
    "soda":     "鲜榨果汁与汽水",
    "cocktail": "鸡尾酒与美酒",
    "potion":   "RPG 炼金药水",
    "lab":      "科学实验室试剂",
    "element":  "熔岩、金属与元素",
    "sweet":    "甜品、酱料与粘稠液",
    "cyber":    "赛博霓虹与奇幻艺术",
}


def load_catalog():
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "catalog.json")
    with open(path, "r", encoding="utf-8") as f:
        return json.load(f)


def write_catalog_md(catalog):
    ref_path = os.path.join(
        os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
        "references",
        "catalog.md",
    )
    os.makedirs(os.path.dirname(ref_path), exist_ok=True)
    lines = ["# 100 Liquid Pixel-Art Presets Catalog\n"]
    cur_cat = None
    for p in catalog:
        if p["category"] != cur_cat:
            cur_cat = p["category"]
            lines.append(f"\n## {cur_cat} — {CAT_ZH.get(cur_cat, cur_cat)}\n")
            lines.append("| ID | Slug | 中文名 | Vessel | Motion | Effect |")
            lines.append("| :--- | :--- | :--- | :--- | :--- | :--- |")
        lines.append(
            f"| `{p['id']}` | `{p['slug']}` | {p['name_zh']} | `{p['vessel']}` | `{p['motion']}` | `{p['effect']}` |"
        )
    with open(ref_path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    print(f"Wrote {ref_path}")


def build_atlas_and_html(out_dir, catalog):
    # 1. Build 10x10 overview atlas (each cell 128x128 showing a representative mid-action frame)
    sz = 128
    atlas = Image.new("RGB", (10 * sz, 10 * sz), (18, 20, 26))
    draw = ImageDraw.Draw(atlas)

    present = []
    for idx, p in enumerate(catalog):
        fn = f"{p['id']}_{p['slug']}.gif"
        fp = os.path.join(out_dir, fn)
        if not os.path.exists(fp):
            continue
        present.append((p, fn))
        gif = Image.open(fp)
        # Pick lively representative frame (frame ~22 for pour/fizz/layered, frame ~12 for loops)
        pick = min(gif.n_frames - 1, 22 if p["motion"] in ("pour", "fizz", "layered") else 12)
        gif.seek(pick)
        im = gif.convert("RGB").resize((sz, sz), Image.Resampling.NEAREST)
        r, c = divmod(idx, 10)
        ox, oy = c * sz, r * sz
        atlas.paste(im, (ox, oy))
        draw.rectangle([ox, oy, ox + sz - 1, oy + sz - 1], outline=(45, 50, 62))
        draw.text((ox + 4, oy + 3), f"{p['id']} {p['slug'][:12]}", fill=(255, 240, 120))

    atlas_path = os.path.join(out_dir, "atlas_100.png")
    atlas.save(atlas_path)
    print(f"Saved {atlas_path}")

    # 2. Build interactive zero-dependency HTML gallery playing all 100 GIFs live!
    cards_html = []
    for p, fn in present:
        cards_html.append(
            f'<div class="card" data-cat="{p["category"]}" data-q="{p["id"]} {p["slug"]} {p["name_zh"]} {p["vessel"]} {p["motion"]} {p["effect"]}">'
            f'<img src="{fn}" alt="{p["name_zh"]}" loading="lazy"/>'
            f'<div class="meta"><b>#{p["id"]} {p["name_zh"]}</b>'
            f'<span>{p["vessel"]} · {p["motion"]} · {p["effect"]}</span></div></div>'
        )

    cat_btns = ['<button class="active" data-cat="all">全部 (100)</button>']
    for k, zh in CAT_ZH.items():
        cat_btns.append(f'<button data-cat="{k}">{zh}</button>')

    html = f"""<!doctype html>
<html lang="zh-CN">
<head>
<meta charset="utf-8"/>
<title>Pixel Liquid GIF 100 全集画廊</title>
<style>
  body {{ margin:0; font-family: system-ui, sans-serif; background:#141720; color:#eef2f8; }}
  header {{ position:sticky; top:0; z-index:10; background:#1b1f2cEE; backdrop-filter:blur(8px); padding:16px 24px; border-bottom:1px solid #2d3347; }}
  h1 {{ margin:0 0 10px; font-size:20px; }}
  .controls {{ display:flex; flex-wrap:wrap; gap:8px; align-items:center; }}
  button {{ background:#262c3d; color:#d2daf0; border:1px solid #39425c; border-radius:6px; padding:6px 12px; cursor:pointer; font-size:13px; }}
  button.active, button:hover {{ background:#3d86da; color:#fff; border-color:#68b3f3; }}
  input {{ background:#141720; color:#fff; border:1px solid #39425c; border-radius:6px; padding:6px 12px; font-size:13px; min-width:200px; }}
  .grid {{ display:grid; grid-template-columns:repeat(auto-fill, minmax(170px, 1fr)); gap:14px; padding:20px 24px; }}
  .card {{ background:#1d2230; border:1px solid #2d3448; border-radius:10px; overflow:hidden; text-align:center; transition:transform .15s; }}
  .card:hover {{ transform:translateY(-3px); border-color:#68b3f3; }}
  .card img {{ width:100%; aspect-ratio:1/1; image-rendering:pixelated; display:block; }}
  .meta {{ padding:8px; font-size:12px; }}
  .meta b {{ display:block; margin-bottom:3px; color:#f4f8ff; }}
  .meta span {{ color:#8c9ab8; font-size:11px; }}
</style>
</head>
<body>
<header>
  <h1>🧪 Pixel Liquid GIF — 100 款像素液体动图全集</h1>
  <div class="controls">
    <input id="q" type="search" placeholder="搜索编号/名称/容器/效果..."/>
    {''.join(cat_btns)}
  </div>
</header>
<div class="grid" id="grid">
  {''.join(cards_html)}
</div>
<script>
const cards = [...document.querySelectorAll('.card')];
const btns = [...document.querySelectorAll('button[data-cat]')];
const q = document.getElementById('q');
let activeCat = 'all';
function filter() {{
  const term = q.value.trim().toLowerCase();
  cards.forEach(c => {{
    const okCat = activeCat === 'all' || c.dataset.cat === activeCat;
    const okQ = !term || c.dataset.q.toLowerCase().includes(term);
    c.style.display = (okCat && okQ) ? '' : 'none';
  }});
}}
btns.forEach(b => b.addEventListener('click', () => {{
  btns.forEach(x => x.classList.remove('active'));
  b.classList.add('active');
  activeCat = b.dataset.cat;
  filter();
}}));
q.addEventListener('input', filter);
</script>
</body>
</html>
"""
    html_path = os.path.join(out_dir, "index.html")
    with open(html_path, "w", encoding="utf-8") as f:
        f.write(html)
    print(f"Saved {html_path} ({len(present)} live GIFs)")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--dir", required=True, help="Directory containing generated GIFs")
    args = parser.parse_args()
    catalog = load_catalog()
    write_catalog_md(catalog)
    build_atlas_and_html(args.dir, catalog)


if __name__ == "__main__":
    main()
