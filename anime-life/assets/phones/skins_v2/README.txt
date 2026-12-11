ANIME LIFE PHONES - RICH UI SKINS v2 for our 9 looks (Hotaru), preview v2
Per-look LAYOUT rebuild (v1 rated 7/10: palettes distinct, layouts too samey).
v1 stays as fallback; same schema, same canvas sizes, same accents and motifs.

Per-look layout grammar (lock / settings / chat / map / camera all follow it):
- 06 Pocket Neko 320x650: stacked card column, cat-ear header, paw-dot bottom nav.
- 08 Tri-Fold Fuji 690x555: THREE SPLIT PANES (nav rail | content | detail pane),
  Fuji motif in the detail pane; chat uses content+detail (thread list) panes.
- 09 Scroll Roll 320x656 closed / 440x656 extended: rolled paper with rods;
  closed = single column, extended = two-column unrolled (threads | conversation).
- 11 Kiku Snap 255x540: top content card + bottom-docked chrysanthemum ring menu.
- 15 Gaku Slider 191x247: chunky slide-in left rail panel + compact content.
- 16 Kuro Game 264x558: game HUD - top status bar with HP bar, corner brackets,
  bottom 5-slot skill dock, slanted row slots.
- 18 Wide Kimono 229x586: asymmetric wrap - wide left band with obi edge stripe,
  vertical nav inside the band, content right.
- 19 Round Tama 340x340: CIRCULAR layouts - radial ring icon menus, central disc
  with concentric arc sliders, ring-road map, circular mask (transparent corners),
  tama tick rim.
- 20 Glass Ghost 340x724: floating translucent panels, diagonally staggered rows,
  scanlines, ghost diagonal accents.

Per look: 5 screens (lock_screen, app_settings, app_camera, app_chat, app_map) in
screens/, sized exactly to the look's main canvas, plus skin.json ("screens":
{name: {file, size}}, accent). Scroll Roll ships both states (_closed/_extended).
Text-free transparent PNGs; the game draws Arabic RTL labels (AL-032 family).
Component family matches Marwan 3's ui skins v2.

Preview only - nothing installed. Generated PNGs, not screenshots.
