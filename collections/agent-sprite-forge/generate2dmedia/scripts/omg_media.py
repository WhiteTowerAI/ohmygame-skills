#!/usr/bin/env python3
"""Native OhMyGame CLI (`omg gen image` / `omg gen video`) route for generate2dmedia.

Runs inside an OhMyGame project (a folder with ``ohmygame.json`` in itself or an ancestor) using the
user's signed-in OhMyGame account or providers configured inside OhMyGame (`omg models`). Stdlib at
import time; Pillow is loaded only when converting a non-PNG generated image to ``generated.png``.
"""
from __future__ import annotations

import argparse
import contextlib
from datetime import datetime, timezone
import hashlib
import json
import math
import os
from pathlib import Path
import re
import shutil
import stat
import subprocess
import sys
import tempfile
import time
import uuid

HERE = Path(__file__).resolve().parent
sys.dont_write_bytecode = True
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))
import cli_media  # noqa: E402
import forge_doctor  # noqa: E402
import generate_media  # noqa: E402
import media_config  # noqa: E402
import media_ledger  # noqa: E402
import media_mp4  # noqa: E402

ROUTE = "omg-cli"
PROJECT_MARKER = "ohmygame.json"
MAX_IMAGE_REFERENCES = 8
STANDARD_RATIOS = {
    "1:1": 1.0,
    "3:2": 3 / 2,
    "2:3": 2 / 3,
    "16:9": 16 / 9,
    "9:16": 9 / 16,
    "4:3": 4 / 3,
    "3:4": 3 / 4,
    "21:9": 21 / 9,
}
LAST_FRAME_KEYS = ("lastFrame", "last_frame", "endImage", "end_image", "tailImage", "tail_image")
_SAFE_REF_NAME = re.compile(r"[^A-Za-z0-9._-]+")
_TRANSIENT_STAGE_PART = re.compile(r"^\..*\.stage-[0-9a-f]{6,}$|^\.tmp(?:-|$)", re.IGNORECASE)


def find_omg_project(start: str | os.PathLike = ".", fallback: str | os.PathLike | None = None) -> Path | None:
    """Walk up from ``start`` (then ``fallback`` if given) looking for ``ohmygame.json``. Spawns nothing."""
    for candidate in (start, fallback):
        if candidate is None:
            continue
        try:
            current = Path(candidate).resolve()
        except OSError:
            continue
        if current.is_file():
            current = current.parent
        for folder in (current, *current.parents):
            marker = folder / PROJECT_MARKER
            try:
                if marker.is_file() and not marker.is_symlink():
                    return folder
            except OSError:
                continue
    return None


def resolve_omg_cli() -> cli_media.RouteCli:
    """Locate the ``omg`` executable via ``forge_doctor.resolve_cli('omg')``."""
    info = forge_doctor.resolve_cli("omg")
    if info.path is None:
        return cli_media.RouteCli([], info)
    if info.path.suffix.lower() == ".py":
        return cli_media.RouteCli([sys.executable, str(info.path)], info)
    return cli_media.RouteCli([str(info.path)], info)


def omg_env() -> dict[str, str]:
    """Environment for ``omg`` child calls: keeps ``OMG_*`` and system paths, strips raw Forge API keys."""
    env = {
        name: value
        for name, value in os.environ.items()
        if name.upper() not in forge_doctor.STRIPPED_ENV
    }
    env["NO_COLOR"] = "1"
    env.setdefault("OMG_NO_BROWSER", "1")
    return env


def _sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def _parse_json_stdout(stdout: str) -> dict | None:
    lines = [line.strip() for line in (stdout or "").splitlines() if line.strip()]
    for line in reversed(lines):
        if line.startswith("{") and line.endswith("}"):
            with contextlib.suppress(ValueError):
                parsed = json.loads(line)
                if isinstance(parsed, dict):
                    return parsed
    with contextlib.suppress(ValueError):
        parsed = json.loads(stdout)
        if isinstance(parsed, dict):
            return parsed
    return None


def _run_omg(argv: list[str], cwd: Path, timeout: float) -> tuple[int, dict | None, str, bool]:
    """Run one ``omg --json`` command in ``cwd`` -> (returncode, parsed_json, raw_err_or_out, timed_out)."""
    try:
        done = subprocess.run(
            argv,
            cwd=str(cwd),
            env=omg_env(),
            stdin=subprocess.DEVNULL,
            capture_output=True,
            timeout=max(1.0, timeout),
            check=False,
            creationflags=forge_doctor.NO_WINDOW,
        )
    except subprocess.TimeoutExpired:
        return -1, None, f"omg did not finish within {timeout:g} s", True
    except OSError as exc:
        raise cli_media.CliMediaError("SPAWN_FAILED", f"could not start OhMyGame CLI ({type(exc).__name__})") from None
    out = done.stdout.decode("utf-8", "replace")
    err = done.stderr.decode("utf-8", "replace")
    payload = _parse_json_stdout(out)
    detail = ""
    if isinstance(payload, dict) and isinstance(payload.get("error"), dict):
        detail = str(payload["error"].get("message") or "")
    if not detail:
        detail = (err.strip() or out.strip())[:300]
    return done.returncode, payload, detail, False


def _classify_omg_error(returncode: int, payload: dict | None, detail: str, *, before_gen: bool = False) -> cli_media.CliMediaError:
    err_obj = payload.get("error") if isinstance(payload, dict) and isinstance(payload.get("error"), dict) else {}
    err_code = str(err_obj.get("code") or "").lower()
    lower = f"{err_code} {detail}".lower()
    clean_msg = cli_media.scrub(detail or f"omg exited {returncode}", 240)
    if returncode == 4 or err_code == "auth_required" or "sign in" in lower or "account login" in lower:
        return cli_media.CliMediaError("AUTH_REQUIRED", f"OhMyGame sign-in required: {clean_msg}")
    if returncode == 3 or err_code == "unavailable":
        code = "TOOL_UNAVAILABLE" if ("nothing here makes" in lower or "turned off" in lower or "no " in lower) else (
            "SPAWN_FAILED" if before_gen else "TOOL_UNAVAILABLE"
        )
        return cli_media.CliMediaError(code, f"OhMyGame media route unavailable: {clean_msg}")
    if any(token in lower for token in ("rate limit", "rate_limit", "429", "quota", "insufficient", "credit")):
        return cli_media.CliMediaError("RATE_LIMIT", f"OhMyGame quota or rate limit: {clean_msg}")
    if any(token in lower for token in ("moderation", "content_policy", "safety", "blocked by policy")):
        return cli_media.CliMediaError("MODERATION", f"OhMyGame moderation refusal: {clean_msg}")
    if returncode == 2 or err_code in ("usage", "invalid_input"):
        return cli_media.CliMediaError("INVALID_REQUEST", f"OhMyGame rejected the parameters: {clean_msg}")
    return cli_media.CliMediaError("GENERATION_FAILED", f"OhMyGame generation failed: {clean_msg}")


def _schema_choices(prop: object) -> list:
    if not isinstance(prop, dict):
        return []
    if isinstance(prop.get("enum"), list) and prop["enum"]:
        return list(prop["enum"])
    if isinstance(prop.get("anyOf"), list):
        vals = [opt.get("const") for opt in prop["anyOf"] if isinstance(opt, dict) and "const" in opt]
        if vals:
            return vals
    if "const" in prop:
        return [prop["const"]]
    return []


def _accepts_images(model_info: dict, count: int) -> bool:
    if count <= 0:
        return True
    limit = model_info.get("maxImages")
    return not isinstance(limit, int) or limit >= count


def probe_omg_model(prefix: list[str], project_root: Path, kind: str, explicit_model: str | None,
                    *, min_images: int = 0, timeout: float = 30.0) -> tuple[dict, bool, list[str]]:
    """Query ``omg models <kind> --json`` -> (selected_model, send_model_flag, notes)."""
    code, payload, detail, timed_out = _run_omg([*prefix, "models", kind, "--json"], project_root, min(timeout, 45.0))
    if timed_out:
        raise cli_media.CliMediaError("SPAWN_FAILED", "omg models timed out while connecting to the OhMyGame engine")
    if code != 0 or not isinstance(payload, dict) or payload.get("ok") is not True:
        raise _classify_omg_error(code, payload, detail, before_gen=True)
    media_list = ((payload.get("result") or {}).get("data") or {}).get("media")
    section = next((m for m in (media_list or []) if isinstance(m, dict) and m.get("media") == kind), None)
    if not isinstance(section, dict):
        raise cli_media.CliMediaError("TOOL_UNAVAILABLE", f"OhMyGame did not report {kind} models")
    if section.get("off") and not explicit_model:
        raise cli_media.CliMediaError("TOOL_UNAVAILABLE", f"OhMyGame {kind} generation is turned off for this project")
    models = [m for m in (section.get("models") or []) if isinstance(m, dict) and isinstance(m.get("name"), str)]
    if not models:
        raise cli_media.CliMediaError(
            "TOOL_UNAVAILABLE",
            f"OhMyGame has no {kind} model configured (sign in with 'omg account login' or configure a provider)",
        )
    if explicit_model:
        exact = next((m for m in models if m["name"] == explicit_model), None)
        if exact is None and "/" not in explicit_model:
            suffix = [m for m in models if m["name"].endswith("/" + explicit_model)]
            exact = suffix[0] if len(suffix) == 1 else None
        if exact is None:
            names = ", ".join(m["name"] for m in models[:8])
            raise cli_media.CliMediaError(
                "TOOL_UNAVAILABLE",
                f"OhMyGame has no {kind} model {explicit_model!r} (available: {names})",
            )
        return exact, True, []
    default_model = next((m for m in models if m.get("default")), models[0])
    if _accepts_images(default_model, min_images):
        return default_model, False, []
    capable = next((m for m in models if _accepts_images(m, min_images)), None)
    if capable is not None:
        max_default = default_model.get("maxImages", 0)
        note = (
            f"OhMyGame default model {default_model['name']} takes at most {max_default} reference "
            f"image{'s' if max_default != 1 else ''}; switched to {capable['name']}"
        )
        return capable, True, [note]
    return default_model, False, []


def fit_aspect_ratio(size: str | None, settings: dict, has_references: bool, model_name: str) -> tuple[str | None, list[str]]:
    """Choose an ``--aspect-ratio`` accepted by the OhMyGame model's schema, or None."""
    notes: list[str] = []
    if not size or size == "auto" or "aspectRatio" not in settings:
        return None, notes
    if has_references and model_name.startswith("xai/"):
        return None, notes
    try:
        width, height = (int(part) for part in size.split("x", 1))
        target = width / height
    except (ValueError, ZeroDivisionError):
        return None, notes
    allowed = [str(c) for c in _schema_choices(settings.get("aspectRatio")) if isinstance(c, str)]
    candidates: dict[str, float] = {}
    for ratio_str in (allowed or list(STANDARD_RATIOS)):
        if ratio_str in STANDARD_RATIOS:
            candidates[ratio_str] = STANDARD_RATIOS[ratio_str]
        elif ":" in ratio_str:
            with contextlib.suppress(ValueError, ZeroDivisionError):
                a, b = (float(x) for x in ratio_str.split(":", 1))
                if a > 0 and b > 0:
                    candidates[ratio_str] = a / b
    if not candidates:
        return None, notes
    best = min(candidates, key=lambda name: abs(math.log(target / candidates[name])))
    return best, notes


def fit_video_params(duration: int, resolution: str, has_last_frame: bool, num_first_refs: int,
                     model_info: dict) -> tuple[dict, list[str]]:
    """Fit video duration, resolution, frame-reference mode, and last-frame pinning against ``model_info['settings']``."""
    settings = model_info.get("settings") if isinstance(model_info.get("settings"), dict) else {}
    model_name = model_info["name"]
    notes: list[str] = []
    fitted: dict = {
        "durationUsed": duration,
        "sendSeconds": None,
        "sendResolution": None,
        "imagesAs": None,
        "lastFrameMode": None,
        "lastFrameKey": None,
    }

    if "seconds" in settings:
        sec_prop = settings.get("seconds")
        choices = [float(x) for x in _schema_choices(sec_prop) if isinstance(x, (int, float)) and not isinstance(x, bool)]
        if choices:
            nearest = min(choices, key=lambda val: abs(val - duration))
            used = int(nearest) if float(nearest).is_integer() else nearest
        else:
            used = duration
            if isinstance(sec_prop, dict):
                lo = sec_prop.get("minimum")
                hi = sec_prop.get("maximum")
                if isinstance(lo, (int, float)) and used < lo:
                    used = int(math.ceil(lo))
                if isinstance(hi, (int, float)) and used > hi:
                    used = int(math.floor(hi))
        fitted["sendSeconds"] = used
        fitted["durationUsed"] = int(round(used))
        if fitted["durationUsed"] != duration:
            notes.append(f"{model_name} renders {fitted['durationUsed']} s, the nearest allowed length to {duration} s")
    else:
        notes.append(f"{model_name} takes no --seconds parameter; using its default clip length")

    if "resolution" in settings:
        allowed = [str(c) for c in _schema_choices(settings.get("resolution")) if isinstance(c, str)]
        if not allowed:
            fitted["sendResolution"] = resolution
        else:
            exact = next((c for c in allowed if c.lower() == resolution.lower()), None)
            if exact is not None:
                fitted["sendResolution"] = exact
            else:
                notes.append(f"{model_name} does not list resolution {resolution} ({', '.join(allowed)}); using default")

    images_as_choices = [str(c) for c in _schema_choices(settings.get("imagesAs")) if isinstance(c, str)]
    supports_frame_mode = "imagesAs" in settings and (not images_as_choices or "frame" in images_as_choices)
    if supports_frame_mode and num_first_refs >= 1:
        # OhMyGame custom video providers (Seedance, OpenRouter Video) treat images[] as first_frame/last_frame
        # when imagesAs="frame", instead of style input_references.
        fitted["imagesAs"] = "frame"

    if has_last_frame:
        max_images = model_info.get("maxImages")
        can_take_pair = not isinstance(max_images, int) or max_images >= (num_first_refs + 1)
        key = next((k for k in LAST_FRAME_KEYS if k in settings), None)
        if supports_frame_mode and can_take_pair:
            fitted["lastFrameMode"] = "images_pair"
            fitted["imagesAs"] = "frame"
        elif key is not None:
            fitted["lastFrameMode"] = "option_key"
            fitted["lastFrameKey"] = key
        else:
            notes.append(f"the last frame is not pinned: OhMyGame model {model_name} takes the first frame only")
    return fitted, notes


def _is_transient_in_project_path(rel: Path) -> bool:
    """True when ``rel`` sits inside an ephemeral staging directory (e.g. ``.foo.stage-1a2b3c4d/``) that vanishes after the run."""
    return any(_TRANSIENT_STAGE_PART.match(part) is not None for part in rel.parts[:-1])


def _stage_project_ref(src: Path, ref_sha256: str, project_root: Path) -> str:
    """Return a durable project-relative POSIX path for ``src``.

    OhMyGame's ``omg gen`` registers every ``--images`` path on the project Canvas (``.ohmygame/assets.json``).
    Files outside ``project_root`` or inside ephemeral ``.stage-*`` folders are stored content-addressed under
    ``.ohmygame/media/forge-refs/<sha12>-<name>`` so Canvas nodes never hold broken dangling links.
    """
    resolved_root = project_root.resolve()
    resolved_src = src.resolve()
    try:
        rel = resolved_src.relative_to(resolved_root)
        if not _is_transient_in_project_path(rel):
            return rel.as_posix()
    except ValueError:
        pass
    refs_dir = resolved_root / ".ohmygame" / "media" / "forge-refs"
    refs_dir.mkdir(parents=True, exist_ok=True)
    raw_name = _SAFE_REF_NAME.sub("-", src.name).strip("-.") or "ref.png"
    if "." not in raw_name and src.suffix:
        raw_name += src.suffix.lower()
    staged = refs_dir / f"{ref_sha256[:12]}-{raw_name[:64]}"
    if not staged.is_file():
        fd, tmp_name = tempfile.mkstemp(prefix=f".{staged.name}.", suffix=".tmp", dir=str(refs_dir))
        os.close(fd)
        tmp_path = Path(tmp_name)
        try:
            shutil.copyfile(resolved_src, tmp_path)
            os.replace(tmp_path, staged)
        finally:
            tmp_path.unlink(missing_ok=True)
    return staged.resolve().relative_to(resolved_root).as_posix()


def _inspect_generated_file(path: Path, project_root: Path, kind: str, ref_hashes: set[str]) -> tuple[bytes, dict, dict | None]:
    """Read, validate and (for non-PNG images) convert the file ``omg gen`` produced."""
    try:
        info = os.lstat(path)
    except OSError:
        raise cli_media.CliMediaError("ARTIFACT_MISSING", f"OhMyGame reported {path.name}, which does not exist") from None
    if not stat.S_ISREG(info.st_mode):
        raise cli_media.CliMediaError("ARTIFACT_PATH_REJECTED", "OhMyGame output is not a regular file")
    resolved_root = project_root.resolve()
    resolved_file = path.resolve()
    try:
        rel = resolved_file.relative_to(resolved_root).as_posix()
    except ValueError:
        raise cli_media.CliMediaError("ARTIFACT_PATH_REJECTED", "OhMyGame output lies outside the project root") from None
    lo, hi = cli_media.ARTIFACT_LIMITS[kind]
    if not (lo <= info.st_size <= hi):
        raise cli_media.CliMediaError("ARTIFACT_INVALID", f"OhMyGame output size ({info.st_size} B) is outside {lo}..{hi} B")
    data = resolved_file.read_bytes()
    digest = _sha256(data)
    mtime = media_ledger.utc_timestamp(datetime.fromtimestamp(info.st_mtime, timezone.utc))

    magic = cli_media.magic_format(data)
    if kind == "image":
        if digest in ref_hashes:
            raise cli_media.CliMediaError("ARTIFACT_INVALID", "the output is a copy of a reference image, not a new image")
        if magic is None or magic[0] not in ("PNG", "JPEG", "WEBP"):
            raise cli_media.CliMediaError("ARTIFACT_INVALID", "OhMyGame returned bytes that are not PNG, JPEG or WebP")
        fmt, ext = magic
        decoded = cli_media.decode_image(data)
        meta = {
            "format": fmt,
            "ext": ext,
            "bytes": len(data),
            "sha256": digest,
            "mtime": mtime,
            "source": f"OMG_PROJECT/{rel}",
            **decoded,
        }
        data, meta, converted = cli_media.png_artifact(data, meta)
        return data, meta, converted

    if magic is None or magic[0] != "MP4":
        raise cli_media.CliMediaError("ARTIFACT_INVALID", "OhMyGame returned bytes that are not an MP4 video container")
    with contextlib.suppress(Exception):
        stripped, _ = media_mp4.remove_audio(data)
        if stripped:
            data = stripped
            digest = _sha256(data)
    meta = {
        "format": "MP4",
        "ext": ".mp4",
        "bytes": len(data),
        "sha256": digest,
        "mtime": mtime,
        "source": f"OMG_PROJECT/{rel}",
    }
    return data, meta, None


def dry_run_plan(*, kind: str, cli: cli_media.RouteCli, project_root: Path, prompt_file: Path,
                 references: list[Path], last_frame: Path | None, size: str | None,
                 duration: int, resolution: str, out_dir: Path, explicit_model: str | None,
                 input_warnings: list[str]) -> dict:
    """Return the dry-run plan without spawning ``omg`` or writing any file."""
    cmd = [*cli.prefix, "gen", kind, f"--prompt=<prompt:{Path(prompt_file).name}>"]
    if explicit_model:
        cmd.append(f"--model={explicit_model}")
    if kind == "image" and size and size != "auto":
        with contextlib.suppress(Exception):
            w, h = (int(x) for x in size.split("x", 1))
            ratio = min(STANDARD_RATIOS, key=lambda r: abs(math.log((w / h) / STANDARD_RATIOS[r])))
            cmd.append(f"--aspect-ratio={ratio}")
    if kind == "video":
        cmd += [f"--seconds={duration}", f"--resolution={resolution}"]
    for ref in references:
        cmd.append(f"--images={Path(ref).name}")
    cmd += ["--yes", "--json"]
    notes = []
    if kind == "video" and last_frame is not None:
        notes.append("last-frame pinning depends on the active OhMyGame video model (`omg models video`)")
    return {
        "estimateUsd": 0.0,
        "estimate": "OhMyGame configured media model (subscription quota or configured provider)",
        "warnings": list(input_warnings),
        "command": [forge_doctor.ascii_text(forge_doctor._mask_home(str(part))) for part in cmd],
        "notes": notes,
        "projectRoot": forge_doctor.display_path(project_root),
    }


def execute_omg(*, kind: str, prompt_file: Path, references: list[Path], last_frame: Path | None = None,
                size: str | None = "1024x1024", duration: int = 6, resolution: str = "720p",
                out_dir: Path, project_dir: Path, purpose: str | None = None, timeout: float | None = None,
                max_calls: int | None = None, allow_duplicate: bool = True, verification: bool = False,
                settings: dict | None = None) -> dict:
    """Execute one image or video generation through ``omg gen`` and publish a ``job_v2`` folder."""
    cli = resolve_omg_cli()
    if cli.info.path is None or not cli.prefix:
        raise cli_media.CliMediaError("NOT_INSTALLED", f"the OhMyGame CLI {cli.info.problem or 'is not installed'}")
    project_root = find_omg_project(project_dir, out_dir)
    if project_root is None:
        raise cli_media.CliMediaError(
            "TOOL_UNAVAILABLE",
            f"{Path(project_dir).resolve().name} is not an OhMyGame project (no {PROJECT_MARKER}; run 'omg init')",
        )
    if os.path.lexists(out_dir):
        raise cli_media.CliMediaError("OUTPUT_EXISTS", f"{Path(out_dir).name} already exists; choose a new --out-dir")

    prompt = cli_media.load_prompt(Path(prompt_file))
    prompt_sha = _sha256(prompt.encode("utf-8"))
    ref_inspected = [generate_media.inspect_image(ref) for ref in references]
    ref_hashes = {meta["sha256"] for meta, _ in ref_inspected}
    last_inspected = generate_media.inspect_image(last_frame) if (kind == "video" and last_frame is not None) else None

    if settings is None:
        settings, _ = media_config.load_config()
    try:
        explicit_model, _ = media_config.omg_model(settings)
    except ValueError as exc:
        raise cli_media.CliMediaError("INVALID_REQUEST", str(exc)) from None

    limit_s = float(timeout if timeout is not None else (600.0 if kind == "video" else 300.0))
    version_text, version = forge_doctor.probe_version(cli.prefix, "omg")
    model_info, send_model_flag, probe_notes = probe_omg_model(
        cli.prefix,
        project_root,
        kind,
        explicit_model,
        min_images=len(references),
        timeout=min(limit_s, 45.0),
    )
    model_name = model_info["name"]
    model_settings = model_info.get("settings") if isinstance(model_info.get("settings"), dict) else {}

    max_images = model_info.get("maxImages")
    if isinstance(max_images, int) and len(references) > max_images:
        limit_word = "no reference images" if max_images == 0 else f"at most {max_images} reference image{'s' if max_images != 1 else ''}"
        raise cli_media.CliMediaError("TOOL_UNAVAILABLE", f"OhMyGame model {model_name} takes {limit_word}")

    notes: list[str] = list(probe_notes)
    aspect_ratio = None
    duration_used = duration
    send_seconds = None
    send_resolution = None
    images_as_mode = None
    last_frame_mode = None
    last_frame_key = None
    if kind == "image":
        aspect_ratio, ratio_notes = fit_aspect_ratio(size, model_settings, bool(references), model_name)
        notes.extend(ratio_notes)
    else:
        fitted, video_notes = fit_video_params(duration, resolution, last_frame is not None, len(references), model_info)
        notes.extend(video_notes)
        duration_used = fitted["durationUsed"]
        send_seconds = fitted["sendSeconds"]
        send_resolution = fitted["sendResolution"]
        images_as_mode = fitted["imagesAs"]
        last_frame_mode = fitted["lastFrameMode"]
        last_frame_key = fitted["lastFrameKey"]

    last_frame_pinned = bool(last_frame is not None and last_frame_mode is not None)
    tool_name = "image_to_video" if kind == "video" else "image_gen"
    capability = next(c for c in forge_doctor.CAPABILITIES if c.route == ROUTE and c.tool == tool_name)
    proofs, _ = forge_doctor.load_proofs(project_dir)
    best_proof, _ = forge_doctor.find_proof(proofs, capability, version)
    verified_before = bool(best_proof and best_proof.get("level") == "VERIFIED")

    options_fp: dict = {"tool": tool_name}
    if kind == "image" and aspect_ratio:
        options_fp["aspectRatio"] = aspect_ratio
    if kind == "video":
        options_fp["duration"] = duration_used
        if send_resolution:
            options_fp["resolution"] = send_resolution
        if last_frame_pinned:
            options_fp["lastFramePinned"] = True
    if verification and version:
        options_fp["verifies"] = version

    plan_for_fp = {
        "provider": "ohmygame",
        "kind": kind,
        "route": ROUTE,
        "requestedModel": model_name,
        "model": model_name,
        "options": options_fp,
        "promptSha256": prompt_sha,
    }
    ref_meta_list = [meta for meta, _ in ref_inspected]
    if last_inspected is not None and last_frame_pinned:
        ref_meta_list.append(last_inspected[0])
    fingerprint = media_ledger.fingerprint(plan_for_fp, [m["sha256"] for m in ref_meta_list])

    ledger = media_ledger.Ledger(project_dir)
    out_rel = cli_media._portable(Path(out_dir), Path(project_dir))
    attempt = 1 + sum(
        1 for entry in ledger.entries().values()
        if entry.get("fingerprint") == fingerprint and entry["status"] != "not_sent"
    )
    ledger_entry = {
        "jobDir": out_rel,
        "fingerprint": fingerprint,
        "provider": "ohmygame",
        "model": model_name,
        "kind": kind,
        "route": ROUTE,
        "reservedUsd": 0.0,
        "quotaCall": True,
    }
    try:
        reservation = ledger.reserve(
            ledger_entry,
            max_calls=max_calls,
            refuse_duplicate=not allow_duplicate,
            session=media_ledger.session_limits(),
        )
    except media_ledger.DuplicateRequest as exc:
        raise cli_media.CliMediaError("DUPLICATE", f"{exc}; reuse it, or pass --allow-duplicate") from None
    except media_ledger.CapExceeded as exc:
        raise cli_media.CliMediaError("CAP", f"{exc}; nothing was run") from None
    except (media_ledger.LedgerError, OSError) as exc:
        raise cli_media.CliMediaError("LEDGER", f"the ledger could not be used ({cli_media.scrub(exc, 120)})") from None

    run_id = uuid.uuid4().hex
    started = datetime.now(timezone.utc)
    wall_t0 = time.perf_counter()
    outcome = "unknown"
    try:
        staged_refs = [
            _stage_project_ref(Path(ref), meta["sha256"], project_root)
            for ref, (meta, _) in zip(references, ref_inspected)
        ]
        # Pass all values via inline `--flag=value` so `crates/omg/src/args.rs` never misinterprets
        # prompts or file paths beginning with `--` as unknown CLI flags.
        argv = [*cli.prefix, "gen", kind, f"--prompt={prompt}"]
        if send_model_flag:
            argv.append(f"--model={model_name}")
        if kind == "image" and aspect_ratio:
            argv.append(f"--aspect-ratio={aspect_ratio}")
        if kind == "video":
            if send_seconds is not None:
                argv.append(f"--seconds={send_seconds}")
            if send_resolution is not None:
                argv.append(f"--resolution={send_resolution}")
        for rel_ref in staged_refs:
            argv.append(f"--images={rel_ref}")
        extra_options: dict = {}
        if kind == "video":
            if images_as_mode:
                extra_options["imagesAs"] = images_as_mode
            if last_frame is not None and last_inspected is not None and last_frame_mode == "images_pair":
                staged_last = _stage_project_ref(Path(last_frame), last_inspected[0]["sha256"], project_root)
                argv.append(f"--images={staged_last}")
            elif last_frame is not None and last_inspected is not None and last_frame_mode == "option_key" and last_frame_key:
                staged_last = _stage_project_ref(Path(last_frame), last_inspected[0]["sha256"], project_root)
                extra_options[last_frame_key] = staged_last
        if extra_options:
            argv.append(f"--options={json.dumps(extra_options, separators=(',', ':'))}")
        first_wait = min(limit_s, 110.0)
        argv += ["--yes", f"--wait={first_wait:g}", "--json"]

        deadline = wall_t0 + limit_s
        code, payload, detail, timed_out = _run_omg(argv, project_root, timeout=first_wait + 30.0)
        while not timed_out and code == 5 and isinstance(payload, dict):
            job_obj = payload.get("job")
            job_id = job_obj.get("id") if isinstance(job_obj, dict) else None
            remaining = deadline - time.perf_counter()
            if not isinstance(job_id, str) or not job_id or remaining <= 0:
                timed_out = True
                break
            chunk = min(remaining, 110.0)
            code, payload, detail, timed_out = _run_omg(
                [*cli.prefix, "job", "wait", job_id, f"--wait={chunk:g}", "--json"],
                project_root,
                timeout=chunk + 30.0,
            )

        provider_ms = round((time.perf_counter() - wall_t0) * 1000)
        if timed_out:
            outcome = "unknown"
            raise cli_media.CliMediaError("TIMEOUT", f"OhMyGame generation did not finish within {limit_s:g} s")
        if code != 0 or not isinstance(payload, dict) or payload.get("ok") is not True:
            err = _classify_omg_error(code, payload, detail, before_gen=False)
            outcome = "not_sent" if err.code in ("SPAWN_FAILED", "INVALID_REQUEST") else "failed"
            raise err

        result_obj = payload.get("result") if isinstance(payload.get("result"), dict) else {}
        files = [f for f in (result_obj.get("files") or []) if isinstance(f, str) and f.strip()]
        if not files:
            outcome = "failed"
            raise cli_media.CliMediaError("ARTIFACT_MISSING", "OhMyGame finished without returning an output file")
        raw_path = Path(files[0])
        gen_path = raw_path if raw_path.is_absolute() else (project_root / raw_path)
        data, meta, converted = _inspect_generated_file(gen_path, project_root, kind, ref_hashes)

        returned_data = result_obj.get("data") if isinstance(result_obj.get("data"), dict) else {}
        returned_model = str(returned_data.get("model") or model_name)
        completed = datetime.now(timezone.utc)
        job_doc = {
            "schemaVersion": 2,
            "provider": "ohmygame",
            "kind": kind,
            "route": ROUTE,
            "requestedModel": model_name,
            "returnedModel": returned_model,
            "options": options_fp,
            "promptSha256": prompt_sha,
            "references": [{"sha256": m["sha256"], "size": m["size"], "mime": m["mime"], "bytes": m["bytes"]} for m in ref_meta_list],
            "execution": "execute",
            "status": "done",
            "artSource": "host_image",
            "consent": {
                "route": ROUTE,
                "provider": "ohmygame",
                "model": returned_model,
                "calls": 1,
                "estimateUsd": 0.0,
                "quota": True,
                "account": "the user's OhMyGame account or configured OhMyGame provider",
            },
            "estimate": {
                "usd": 0.0,
                "currency": "USD",
                "basis": "OhMyGame configured media model (subscription quota or configured provider)",
                "pricesVersion": "local-quota",
                "items": [],
            },
            "fingerprint": fingerprint,
            "ledger": {"reservationId": reservation, "status": "done"},
            "cliRun": {
                "tool": f"omg_media/{forge_doctor.FORGE_PACKAGE_VERSION}",
                "runId": run_id,
                "cwd": ".",
                "startedAt": media_ledger.utc_timestamp(started),
                "version": version,
                "versionText": version_text,
                "recipe": capability.recipe,
                "home": "OMG_HOME",
                "verifiedBefore": verified_before,
            },
            "adoption": {
                "method": "ohmygame-project-media",
                "source": meta["source"],
                "sourceSha256": _sha256(gen_path.read_bytes()),
                "sourceMtime": meta["mtime"],
                "freshAfter": media_ledger.utc_timestamp(started),
                "checks": [
                    "inside the OhMyGame project root",
                    "regular file of a sane size",
                    "magic bytes",
                    "decodes" if kind == "image" else "MP4 container header",
                    "PNG (converted when the model returned another format)" if kind == "image" else "verified video container",
                    "exclusive copy with matching sha256",
                ],
                **({"converted": converted} if converted is not None else {}),
            },
            "receipt": {
                "startedAt": media_ledger.utc_timestamp(started),
                "submittedAt": media_ledger.utc_timestamp(started),
                "completedAt": media_ledger.utc_timestamp(completed),
                "wallMs": round((time.perf_counter() - wall_t0) * 1000),
                "providerMs": provider_ms,
                "attempt": attempt,
                "purpose": (purpose[:200] if purpose else f"omg_media {kind}"),
                "toolVersion": forge_doctor.FORGE_PACKAGE_VERSION,
                "outcomeCode": "ok",
            },
        }
        artifact = cli_media.publish(Path(out_dir), prompt, data, meta, job_doc, Path(project_dir))
        outcome = "done"
        ledger.commit(reservation, status="done", sha256=meta["sha256"])
        cli_media.record_proof(
            Path(project_dir),
            capability,
            version,
            version_text,
            "VERIFIED",
            run_id,
            out_rel,
            meta["sha256"],
        )
        return {
            "artifact": str(Path(out_dir) / artifact["path"]),
            "sha256": meta["sha256"],
            "estimateUsd": 0.0,
            "job": str(Path(out_dir) / "job.json"),
            "verifiedBefore": verified_before,
            "notes": notes,
            "model": returned_model,
            "lastFrameUsed": last_frame_pinned,
            "durationUsed": duration_used,
        }
    except Exception:
        with contextlib.suppress(media_ledger.LedgerError, OSError):
            ledger.commit(reservation, status=outcome)
        raise


def run_from_route(args: argparse.Namespace, settings: dict | None = None) -> dict:
    """Adapter entry point called by ``route_media.py`` for ``local:omg-cli``."""
    refs = [Path(r) for r in (args.reference if args.command == "image" else ([args.reference] if args.reference else []))]
    last_frame = Path(args.last_frame) if getattr(args, "last_frame", None) else None
    if args.dry_run:
        cli = resolve_omg_cli()
        project_root = find_omg_project(args.project_dir, args.out_dir) or Path(args.project_dir).resolve()
        explicit_model = None
        with contextlib.suppress(ValueError):
            explicit_model, _ = media_config.omg_model(settings)
        return dry_run_plan(
            kind=args.command,
            cli=cli,
            project_root=project_root,
            prompt_file=Path(args.prompt_file),
            references=refs,
            last_frame=last_frame,
            size=getattr(args, "size", "1024x1024"),
            duration=getattr(args, "duration", 6),
            resolution=getattr(args, "resolution", "720p"),
            out_dir=Path(args.out_dir),
            explicit_model=explicit_model,
            input_warnings=getattr(args, "input_warnings", []),
        )
    return execute_omg(
        kind=args.command,
        prompt_file=Path(args.prompt_file),
        references=refs,
        last_frame=last_frame,
        size=getattr(args, "size", "1024x1024"),
        duration=getattr(args, "duration", 6),
        resolution=getattr(args, "resolution", "720p"),
        out_dir=Path(args.out_dir),
        project_dir=Path(args.project_dir),
        purpose=args.purpose or f"route_media {args.command}",
        timeout=args.timeout,
        max_calls=args.max_calls,
        allow_duplicate=True,
        settings=settings,
    )


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    for kind in ("image", "video"):
        sub = commands.add_parser(kind, help=f"generate one {kind} via OhMyGame CLI (`omg gen {kind}`)")
        sub.add_argument("--prompt-file", required=True, type=Path)
        if kind == "image":
            sub.add_argument("--reference", action="append", default=[], type=Path)
            sub.add_argument("--size", default="1024x1024")
        else:
            sub.add_argument("--reference", required=True, type=Path)
            sub.add_argument("--last-frame", type=Path)
            sub.add_argument("--duration", type=int, default=6)
            sub.add_argument("--resolution", choices=("480p", "720p", "1080p"), default="720p")
        sub.add_argument("--output-dir", "--out-dir", dest="output_dir", required=True, type=Path)
        sub.add_argument("--project-dir", default=Path("."), type=Path)
        sub.add_argument("--purpose")
        sub.add_argument("--timeout", type=float)
        sub.add_argument("--max-calls", type=int)
        sub.add_argument("--verification", action="store_true")
        sub.add_argument("--allow-duplicate", action="store_true")
        sub.add_argument("--execute", action="store_true", help="run omg gen (without this flag, prints a dry-run plan)")
    return parser


def main(argv: list[str] | None = None) -> int:
    media_ledger._local_utf8_stdio()
    args = build_parser().parse_args(argv)
    refs = list(args.reference) if args.command == "image" else [args.reference]
    try:
        if not args.execute:
            cli = resolve_omg_cli()
            root = find_omg_project(args.project_dir, args.output_dir) or args.project_dir.resolve()
            explicit_model, _ = media_config.omg_model()
            plan = dry_run_plan(
                kind=args.command,
                cli=cli,
                project_root=root,
                prompt_file=args.prompt_file,
                references=refs,
                last_frame=getattr(args, "last_frame", None),
                size=getattr(args, "size", "1024x1024"),
                duration=getattr(args, "duration", 6),
                resolution=getattr(args, "resolution", "720p"),
                out_dir=args.output_dir,
                explicit_model=explicit_model,
                input_warnings=[],
            )
            print(json.dumps({"status": "dry-run", "route": ROUTE, **plan}, ensure_ascii=True, separators=(",", ":")))
            return 0
        out = execute_omg(
            kind=args.command,
            prompt_file=args.prompt_file,
            references=refs,
            last_frame=getattr(args, "last_frame", None),
            size=getattr(args, "size", "1024x1024"),
            duration=getattr(args, "duration", 6),
            resolution=getattr(args, "resolution", "720p"),
            out_dir=args.output_dir,
            project_dir=args.project_dir,
            purpose=args.purpose,
            timeout=args.timeout,
            max_calls=args.max_calls,
            allow_duplicate=args.allow_duplicate,
            verification=args.verification,
        )
        print(json.dumps({"status": "ok", "route": ROUTE, **out}, ensure_ascii=True, separators=(",", ":")))
        return 0
    except (cli_media.CliMediaError, generate_media.MediaError, ValueError) as exc:
        code = getattr(exc, "code", "INVALID_REQUEST")
        print(f"error: {code}: {cli_media.scrub(exc)}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
