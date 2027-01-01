# Originality log

<!--
Read and written by moves_log.py (gd-originality). Keep the two "##" headings (they may be translated:
set "originality.defaults_headings" / "moves_headings" in docs/design/gd.config.json and rename them
here to match; "banned:" can be translated with "banned_prefixes"). One bullet
per entry, fields separated by " · " (or " | ", "｜", " ・ "). Give each entry one to three #tags that
name the trope or mechanism (#betrayal, #countdown), not the content, a theme, the format or the layer;
reuse the tags that already exist (moves_log.py list --only tags). Keep tags in one language.

Defaults: what players of this genre and setting have already seen many times. Fill this section first,
from the genre, the setting and the reference games (gd-game-analysis). A listed default can still be
used, but only with a reason written in DECISIONS.md. Things a project rule forbids start with "banned:".
  - kind · text #tag
  - kind · banned: text (rule) #tag

Moves: the main move behind each off-default choice the user accepted, newest last. Name the move,
not the content, and say what it does rather than which default it replaces:
"the betrayal shows in play as the ally's unit changing color", not the ally's name.
  - YYYY-MM-DD · kind · move #tag · where (chapter, level, screen, asset)

Suggested kinds: hook, mechanic, system, twist, quest, obstacle, enemy, character, name, setting, item,
art, asset, ui, audio, text, store. Any word works; keep them consistent.
-->

## Defaults
- ui · rounded dark-blue SaaS card panels with thin uniform border #template-ui
- audio · single flat 4-second sine drone loop and identical pitch clicks #flat-audio
- feel · full-screen color tint overlay with no particle weather or floating event feedback #flat-feedback

## Moves
- 2027-01-01 · ui · obsidian-and-brass Astral Observatory panels with chamfered corners and gold top rule #observatory-frame · base_theme & MainMenu
- 2027-01-01 · feel · real-time decaying map shake, weather particles, and floating pixel-shadowed event pops #tactile-world · WorldFxOverlay
- 2027-01-01 · ui · asymmetric unboxed left-rail menu framing a live orbiting solar vista and Aporla Studio astrolabe splash #observatory-frame · MainMenu & SplashIntroOverlay (superseded)
- 2027-01-01 · art · 30 deterministic 16x16 4-frame selective-outlined pixel sprite sheets for all 6 races and 24 fauna #sprite-craft · CreatureOverlay & tools/bake_creatures.py
- 2027-01-01 · ui · full-bleed sunlit live-island Main Menu using WorldMapRenderer, carved pixel-art logos, 9-slice wood/brass plaques, Pixelify Sans (OFL), and stepped pixel-curtain splash wipe #live-world-title · MainMenu & SplashIntroOverlay
- 2027-01-01 · art · 1:1 handcrafted pixel props (13), 7-era capitals/settlements/ruins (16), and unified dark-timber-slate/brass HUD theme with Pixelify Sans #one-world-voice · WorldMapRenderer, CivilizationOverlay & base_theme.tres
