# Companion recipes for the WSL dev setup.

[private]
default:
    @just --list

# Copy skills from ~/.gemini/config/plugins into ~/.gemini/config/skills (for T3 Code)
sync-gemini-skills: _sync-gemini-skills && check-gemini-skills

[private]
_sync-gemini-skills:
    #!/usr/bin/env python3
    import json
    import os
    import re
    import shutil
    import stat
    import sys
    from pathlib import Path

    config_dir = Path.home() / ".gemini" / "config"
    plugins_dir = config_dir / "plugins"
    skills_dir = config_dir / "skills"
    manifest_path = config_dir / ".synced-plugin-skills.json"

    # Explicit conflict overrides: (plugin_name, skill_dir_name) -> target_name
    renames = {
        ("emil", "prototype"): "emil-prototype",
    }

    if not plugins_dir.is_dir():
        print(f"No plugins directory found at {plugins_dir}", file=sys.stderr)
        sys.exit(1)

    skills_dir.mkdir(parents=True, exist_ok=True)

    previously_synced: set[str] = set()
    if manifest_path.is_file():
        previously_synced = set(json.loads(manifest_path.read_text(encoding="utf-8")).get("skills", []))


    def discover_plugin_skills(plugin: Path) -> list[Path]:
        # Prefer Gemini-specific skill builds when a plugin ships them (e.g. impeccable).
        gemini_skills = plugin / ".gemini" / "skills"
        if gemini_skills.is_dir():
            found = [
                c for c in sorted(gemini_skills.iterdir())
                if c.is_dir() and (c / "SKILL.md").is_file()
            ]
            if found:
                return found

        manifest = plugin / "plugin.json"
        if not manifest.is_file():
            manifest = plugin / ".antigravity-plugin" / "plugin.json"

        declared = None
        if manifest.is_file():
            declared = json.loads(manifest.read_text(encoding="utf-8")).get("skills")

        skill_dirs: list[Path] = []
        if declared:
            if isinstance(declared, str):
                declared = [declared]
            for entry in declared:
                p = (plugin / entry).resolve()
                if (p / "SKILL.md").is_file():
                    skill_dirs.append(p)
                elif p.is_dir():
                    for c in sorted(p.iterdir()):
                        if c.is_dir() and (c / "SKILL.md").is_file():
                            skill_dirs.append(c)
        elif (plugin / "skills").is_dir():
            for c in sorted((plugin / "skills").iterdir()):
                if c.is_dir() and (c / "SKILL.md").is_file():
                    skill_dirs.append(c)
        elif (plugin / "SKILL.md").is_file():
            skill_dirs.append(plugin)

        return skill_dirs


    def rewrite_skill_name(text: str, new_name: str) -> str:
        m = re.match(r"^(---\s*\n)(.*?)(\n---)", text, re.S)
        if not m:
            raise RuntimeError("Missing YAML frontmatter in SKILL.md")
        fm, count = re.subn(
            r"^name:\s*.*$", f"name: {new_name}", m.group(2), count=1, flags=re.M
        )
        if count != 1:
            raise RuntimeError("Missing 'name:' field in SKILL.md frontmatter")
        return m.group(1) + fm + m.group(3) + text[m.end():]


    def snapshot_dir(src: Path, new_name: str | None = None) -> dict[Path, tuple[bytes, bool]]:
        files: dict[Path, tuple[bytes, bool]] = {}
        for root, dirs, names in os.walk(src):
            dirs[:] = sorted(d for d in dirs if d != ".git")
            for fname in sorted(names):
                fpath = Path(root) / fname
                rel = fpath.relative_to(src)
                is_exec = bool(fpath.stat().st_mode & stat.S_IXUSR)
                if new_name is not None and rel == Path("SKILL.md"):
                    data = rewrite_skill_name(
                        fpath.read_text(encoding="utf-8"), new_name
                    ).encode("utf-8")
                else:
                    data = fpath.read_bytes()
                files[rel] = (data, is_exec)
        return files


    def write_skill_copy(src: Path, dest: Path, new_name: str | None) -> None:
        shutil.copytree(src, dest, ignore=shutil.ignore_patterns(".git"))
        if new_name is not None:
            skill_md = dest / "SKILL.md"
            skill_md.write_text(
                rewrite_skill_name(skill_md.read_text(encoding="utf-8"), new_name),
                encoding="utf-8",
            )


    discovered: list[tuple[str, Path]] = []
    for plugin in sorted(plugins_dir.iterdir()):
        if not plugin.is_dir():
            continue
        for sd in discover_plugin_skills(plugin):
            discovered.append((plugin.name, sd))

    # Assign target names, resolving explicit renames first and any future collisions automatically.
    claimed: set[str] = set()
    plan: list[tuple[str, Path, str, bool]] = []
    for plugin_name, sd in discovered:
        target_name = renames.get((plugin_name, sd.name), sd.name)
        is_renamed = target_name != sd.name
        if target_name in claimed:
            target_name = f"{plugin_name}-{sd.name}"
            is_renamed = True
        claimed.add(target_name)
        plan.append((plugin_name, sd, target_name, is_renamed))

    counts = {"copied": 0, "updated": 0, "unchanged": 0, "pruned": 0, "skipped": 0}
    managed_names: set[str] = set()

    for _, sd, target_name, is_renamed in plan:
        dest = skills_dir / target_name
        rename_to = target_name if is_renamed else None
        expected = snapshot_dir(sd, rename_to)

        if dest.is_symlink():
            current = os.readlink(dest)
            if current.startswith("../plugins/"):
                dest.unlink()
                write_skill_copy(sd, dest, rename_to)
                managed_names.add(target_name)
                counts["copied"] += 1
            else:
                print(f"SKIP {target_name}: non-plugin symlink -> {current}", file=sys.stderr)
                counts["skipped"] += 1
        elif dest.is_dir():
            if snapshot_dir(dest) == expected:
                managed_names.add(target_name)
                counts["unchanged"] += 1
            elif target_name in previously_synced:
                shutil.rmtree(dest)
                write_skill_copy(sd, dest, rename_to)
                managed_names.add(target_name)
                counts["updated"] += 1
            else:
                print(f"SKIP {target_name}: unmanaged directory exists at {dest}", file=sys.stderr)
                counts["skipped"] += 1
        elif dest.exists():
            print(f"SKIP {target_name}: non-directory exists at {dest}", file=sys.stderr)
            counts["skipped"] += 1
        else:
            write_skill_copy(sd, dest, rename_to)
            managed_names.add(target_name)
            counts["copied"] += 1

    # Prune stale plugin copies and any leftover ../plugins/ symlinks.
    for stale_name in sorted(previously_synced - managed_names):
        stale_path = skills_dir / stale_name
        if stale_path.is_dir() and not stale_path.is_symlink():
            shutil.rmtree(stale_path)
            counts["pruned"] += 1

    for entry in sorted(skills_dir.iterdir()):
        if entry.is_symlink() and os.readlink(entry).startswith("../plugins/"):
            entry.unlink()
            counts["pruned"] += 1

    manifest_path.write_text(
        json.dumps({"skills": sorted(managed_names)}, indent=2) + "\n",
        encoding="utf-8",
    )

    print(
        f"Synced {len(plan)} plugin skills -> {skills_dir} "
        f"(copied={counts['copied']}, updated={counts['updated']}, "
        f"unchanged={counts['unchanged']}, pruned={counts['pruned']}, skipped={counts['skipped']})"
    )

# Verify every skill in ~/.gemini/config/skills resolves with unique, valid frontmatter
check-gemini-skills:
    #!/usr/bin/env python3
    import re
    import sys
    from pathlib import Path

    skills_dir = Path.home() / ".gemini" / "config" / "skills"
    if not skills_dir.is_dir():
        print(f"No skills directory found at {skills_dir}", file=sys.stderr)
        sys.exit(1)

    seen: set[str] = set()
    errors: list[str] = []
    entries = sorted(skills_dir.iterdir())

    for entry in entries:
        if entry.is_symlink() and not entry.exists():
            errors.append(f"Broken symlink: {entry}")
            continue
        skill_md = entry / "SKILL.md"
        if not skill_md.is_file():
            errors.append(f"Missing SKILL.md: {entry}")
            continue
        text = skill_md.read_text(encoding="utf-8", errors="replace")
        m = re.match(r"^---\s*\n(.*?)\n---", text, re.S)
        if not m:
            errors.append(f"Missing frontmatter: {skill_md}")
            continue
        nm = re.search(r"^name:\s*(.+)$", m.group(1), re.M)
        dm = re.search(r"^description:\s*(.+)$", m.group(1), re.M)
        if not nm or not dm:
            errors.append(f"Missing name or description: {skill_md}")
            continue
        name = nm.group(1).strip().strip("\"'")
        if name != entry.name:
            errors.append(f"Name mismatch: dir={entry.name} vs frontmatter={name}")
        if name in seen:
            errors.append(f"Duplicate skill name: {name}")
        seen.add(name)

    if errors:
        for err in errors:
            print(f"ERROR: {err}", file=sys.stderr)
        sys.exit(1)

    print(f"Verified {len(seen)} skills in {skills_dir} (0 errors).")
