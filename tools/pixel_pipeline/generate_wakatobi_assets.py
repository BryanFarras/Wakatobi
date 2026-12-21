"""Batch generator for all Wakatobi Intro -> Quest 1 -> Quest 2 -> Quest 3 -> FIN assets.

Uses the locked Wakatobi Master Palette via LibreSpriteMCP/pixel_engine.py + LibreSprite CLI
to produce crisp PNGs, editable .ase sources under <folder>/sources/, and visual contact sheets.
"""

from __future__ import annotations

import json
import os
import sys
from pathlib import Path
from typing import Any

from PIL import Image, ImageDraw

PIPELINE_DIR = Path(r"C:\NewOS\Project\GameDev\AI-Tools\LibreSpriteMCP")
PROJECT_DIR = Path(r"C:\NewOS\Project\GameDev\Wakatobi")
SCRATCH_DIR = Path(
    r"C:\Users\Novanest\.gemini\antigravity-cli\brain\fe3ccf31-eaad-4d1c-a1c8-033d1ff8703d\scratch"
)

if str(PIPELINE_DIR) not in sys.path:
    sys.path.insert(0, str(PIPELINE_DIR))

import pixel_engine  # noqa: E402

TEX_DIR = PROJECT_DIR / "assets" / "textures"


def _paths(subdir: str, filename: str) -> tuple[str, str]:
    base = TEX_DIR / subdir
    src = base / "sources"
    base.mkdir(parents=True, exist_ok=True)
    src.mkdir(parents=True, exist_ok=True)
    png_path = base / f"{filename}.png"
    ase_path = src / f"{filename}.ase"
    return str(png_path), str(ase_path)


def generate_all() -> dict[str, Any]:
    pixel_engine.ensure_gpl_palette()
    results: list[dict[str, Any]] = []

    # 1. Missing NPCs (11 Human Chibi + 1 Village Dog = 12 sheets -> 17 total with existing 5)
    npc_specs: list[tuple[str, dict[str, Any]]] = [
        # Intro
        (
            "$npc_ayah",
            {
                "skin_tone": "tan",
                "hair_style": "glasses_short",
                "outfit_style": "casual_modern",
                "hair_ramp": "hair_dark",
                "primary_ramp": "coastal_blue",
                "secondary_ramp": "ivory_wall",
                "accent_ramp": "turmeric_gold",
                "pants_ramp": "concrete_stone",
            },
        ),
        (
            "$npc_ibu_player",
            {
                "skin_tone": "fair",
                "hair_style": "neat_bun",
                "outfit_style": "casual_modern",
                "hair_ramp": "hair_chestnut",
                "primary_ramp": "terracotta",
                "secondary_ramp": "ivory_wall",
                "accent_ramp": "turmeric_gold",
                "pants_ramp": "ocean_deep",
            },
        ),
        (
            "$npc_murid_sma",
            {
                "skin_tone": "tan",
                "hair_style": "sma_student",
                "outfit_style": "sma_uniform",
                "hair_ramp": "hair_dark",
                "primary_ramp": "ivory_wall",
                "secondary_ramp": "ivory_wall",
                "accent_ramp": "tenun_maroon",
                "pants_ramp": "concrete_stone",
            },
        ),
        # Quest 1
        (
            "$npc_warga_ibu",
            {
                "skin_tone": "tan",
                "hair_style": "hijab",
                "outfit_style": "tenun_villager",
                "hair_ramp": "hair_dark",
                "primary_ramp": "turmeric_gold",
                "secondary_ramp": "ivory_wall",
                "accent_ramp": "tenun_maroon",
                "pants_ramp": "tenun_maroon",
                "veil_ramp": "terracotta",
            },
        ),
        (
            "$npc_warga_bapak",
            {
                "skin_tone": "deep",
                "hair_style": "short",
                "outfit_style": "tenun_villager",
                "hair_ramp": "hair_dark",
                "primary_ramp": "wood_warm",
                "secondary_ramp": "ivory_wall",
                "accent_ramp": "turmeric_gold",
                "pants_ramp": "ocean_deep",
            },
        ),
        (
            "$npc_mas_motor",
            {
                "skin_tone": "tan",
                "hair_style": "cap_casual",
                "outfit_style": "casual_modern",
                "hair_ramp": "hair_dark",
                "primary_ramp": "crimson_karia",
                "secondary_ramp": "ivory_wall",
                "accent_ramp": "turmeric_gold",
                "pants_ramp": "ocean_deep",
            },
        ),
        (
            "$npc_anak_gangsing",
            {
                "skin_tone": "deep",
                "hair_style": "short",
                "outfit_style": "casual_modern",
                "hair_ramp": "hair_dark",
                "primary_ramp": "flora_green",
                "secondary_ramp": "ivory_wall",
                "accent_ramp": "crimson_karia",
                "pants_ramp": "sand_earth",
                "child_scale": True,
            },
        ),
        (
            "$npc_kakek_asing",
            {
                "skin_tone": "tan",
                "hair_style": "elder_mustache",
                "outfit_style": "elder_tunic",
                "hair_ramp": "hair_silver",
                "primary_ramp": "ivory_wall",
                "secondary_ramp": "sand_earth",
                "accent_ramp": "turmeric_gold",
                "pants_ramp": "tenun_maroon",
            },
        ),
        # Quest 2
        (
            "$npc_pemburu",
            {
                "skin_tone": "deep",
                "hair_style": "cap_casual",
                "outfit_style": "poacher_dark",
                "hair_ramp": "hair_dark",
                "primary_ramp": "concrete_stone",
                "secondary_ramp": "wood_warm",
                "accent_ramp": "crimson_karia",
                "pants_ramp": "ocean_deep",
            },
        ),
        (
            "$npc_ketua_lingkungan",
            {
                "skin_tone": "tan",
                "hair_style": "elder_peci",
                "outfit_style": "tenun_villager",
                "hair_ramp": "hair_silver",
                "primary_ramp": "ocean_deep",
                "secondary_ramp": "ivory_wall",
                "accent_ramp": "turmeric_gold",
                "pants_ramp": "tenun_maroon",
            },
        ),
        # Quest 3
        (
            "$npc_wambuliga",
            {
                "skin_tone": "fair",
                "hair_style": "wambuliga_ethereal",
                "outfit_style": "wambuliga_gown",
                "hair_ramp": "hair_silver",
                "primary_ramp": "ocean_shallow",
                "secondary_ramp": "ivory_wall",
                "accent_ramp": "turmeric_gold",
                "pants_ramp": "coastal_blue",
            },
        ),
    ]

    npc_paths: list[tuple[str, str]] = []
    for name, spec in npc_specs:
        png_p, ase_p = _paths("characters", name)
        res = pixel_engine.generate_npc_spritesheet(spec, png_p, export_ase=True, ase_output=ase_p)
        res["kind"] = "npc"
        res["name"] = name
        results.append(res)
        npc_paths.append((name, png_p))

    dog_png, dog_ase = _paths("characters", "$npc_anjing_desa")
    dog_res = pixel_engine.generate_dog_spritesheet(dog_png, export_ase=True, ase_output=dog_ase)
    dog_res["kind"] = "npc"
    dog_res["name"] = "$npc_anjing_desa"
    results.append(dog_res)
    npc_paths.append(("$npc_anjing_desa", dog_png))

    # 2. Item Icons (22 icons)
    items = [
        "pancingan",
        "singkong",
        "bawang_merah",
        "serai",
        "cabai_rawit",
        "kunyit",
        "asam_jawa",
        "kaloli",
        "semprong",
        "gangsing",
        "tempurung_air",
        "cap_musyawarah",
        "batu_sumpah",
        "pecahan_kaca_rindi",
        "kain_tenun_wakatobi",
        "koin_wakatobi",
        "kamera_bawah_laut",
        "tabung_oksigen",
        "coral_seed",
        "inti_karang",
        "koral_bercahaya",
        "karang_rusak",
    ]
    item_paths: list[tuple[str, str]] = []
    for item_id in items:
        png_p, ase_p = _paths("items", item_id)
        res = pixel_engine.generate_item_icon(item_id, png_p, size=32, export_ase=True, ase_output=ase_p)
        res["kind"] = "item"
        res["name"] = item_id
        results.append(res)
        item_paths.append((item_id, png_p))

    # 3. Fish, Creatures, Vehicles, Props
    story_groups: dict[str, list[str]] = {
        "fish": ["ikan_kerapu", "ikan_baronang"],
        "creatures": ["dugong", "imbu_emerge", "penyu_hijau", "hiu_kuning", "koralith"],
        "vehicles": ["sepeda_sprite", "kayak_sprite", "motor_mogok", "perahu_pemburu"],
        "props": [
            "tandu_kansodaa",
            "dekorasi_karia",
            "dapur_tungku",
            "padang_lamun_props",
            "kain_rindi_walillah",
            "gerbang_walillah",
            "peti_walillah",
            "cahaya_petunjuk",
            "mata_air_molii",
            "signpost_wakatobi",
            "meja_jamuan_karia",
            "keranjang_bumbu",
        ],
    }
    creature_prop_paths: list[tuple[str, str]] = []
    for folder, ids in story_groups.items():
        for aid in ids:
            png_p, ase_p = _paths(folder, aid)
            res = pixel_engine.generate_story_asset(aid, png_p, export_ase=True, ase_output=ase_p)
            res["kind"] = folder
            res["name"] = aid
            results.append(res)
            creature_prop_paths.append((f"{folder}/{aid}", png_p))

    # 4. Story Illustrations & FIN Assets + 8 Dialogue Portraits
    story_ids = [
        "intro_jakarta_skyline",
        "intro_phone_ui",
        "naskah_warisan_wakatobi",
        "badge_penjaga_wakatobi",
    ]
    story_paths: list[tuple[str, str]] = []
    for sid in story_ids:
        png_p, ase_p = _paths("story", sid)
        res = pixel_engine.generate_story_asset(sid, png_p, export_ase=True, ase_output=ase_p)
        res["kind"] = "story"
        res["name"] = sid
        results.append(res)
        story_paths.append((sid, png_p))

    portrait_ids = [
        "player",
        "wa_ode",
        "ibu_wa_ode",
        "tetua_adat",
        "nelayan",
        "kakek_asing",
        "wambuliga",
        "imbu",
    ]
    portrait_paths: list[tuple[str, str]] = []
    for pid in portrait_ids:
        fname = f"portrait_{pid}"
        png_p, ase_p = _paths("portraits", fname)
        res = pixel_engine.generate_portrait(pid, png_p, size=64, export_ase=True, ase_output=ase_p)
        res["kind"] = "portrait"
        res["name"] = fname
        results.append(res)
        portrait_paths.append((fname, png_p))

    # Build 4 Contact Sheets in SCRATCH_DIR for visual review
    SCRATCH_DIR.mkdir(parents=True, exist_ok=True)
    sheets = [
        _build_contact_sheet(npc_paths, SCRATCH_DIR / "sheet_1_npcs.png", cols=4, cell_w=240, cell_h=300, max_scale=2),
        _build_contact_sheet(item_paths, SCRATCH_DIR / "sheet_2_items.png", cols=6, cell_w=176, cell_h=176, max_scale=4),
        _build_contact_sheet(creature_prop_paths, SCRATCH_DIR / "sheet_3_creatures_props.png", cols=4, cell_w=280, cell_h=240, max_scale=3),
        _build_contact_sheet(portrait_paths + story_paths, SCRATCH_DIR / "sheet_4_story_portraits.png", cols=4, cell_w=340, cell_h=240, max_scale=2),
    ]

    ase_failures = [r["name"] for r in results if not r.get("libresprite_ok", False)]
    return {
        "total_generated": len(results),
        "ase_failures": ase_failures,
        "contact_sheets": sheets,
        "counts": {
            "npcs": len(npc_paths),
            "items": len(item_paths),
            "fish_creatures_vehicles_props": len(creature_prop_paths),
            "story": len(story_paths),
            "portraits": len(portrait_paths),
        },
    }


def _build_contact_sheet(
    entries: list[tuple[str, str]],
    out_path: Path,
    cols: int,
    cell_w: int,
    cell_h: int,
    max_scale: int,
) -> str:
    rows = (len(entries) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * cell_w, rows * cell_h), (28, 36, 48, 255))
    draw = ImageDraw.Draw(sheet)
    label_h = 26

    for idx, (label, png_path) in enumerate(entries):
        r, c = divmod(idx, cols)
        x0, y0 = c * cell_w, r * cell_h
        # Alternating checkerboard card background
        card_col = (44, 56, 72, 255) if (r + c) % 2 == 0 else (38, 49, 64, 255)
        draw.rectangle([x0 + 4, y0 + 4, x0 + cell_w - 5, y0 + cell_h - 5], fill=card_col, outline=(85, 110, 138, 255))

        with Image.open(png_path) as im_src:
            im = im_src.convert("RGBA")
            avail_w = cell_w - 20
            avail_h = cell_h - label_h - 20
            scale = min(max_scale, max(1, min(avail_w // max(1, im.width), avail_h // max(1, im.height))))
            if im.width * scale > avail_w or im.height * scale > avail_h:
                ratio = min(avail_w / im.width, avail_h / im.height)
                nw, nh = max(1, int(im.width * ratio)), max(1, int(im.height * ratio))
                scaled = im.resize((nw, nh), Image.Resampling.NEAREST)
            else:
                scaled = im.resize((im.width * scale, im.height * scale), Image.Resampling.NEAREST)
            px = x0 + (cell_w - scaled.width) // 2
            py = y0 + 10 + (avail_h - scaled.height) // 2
            sheet.alpha_composite(scaled, (px, py))

        draw.text((x0 + 10, y0 + cell_h - label_h + 2), f"{label} ({im.width}x{im.height})", fill=(242, 232, 208, 255))

    sheet.save(out_path)
    return str(out_path)


if __name__ == "__main__":
    summary = generate_all()
    print(json.dumps(summary, indent=2))
