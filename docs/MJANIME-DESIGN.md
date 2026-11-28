# MJAnime / MJReader visual family

Reference: https://github.com/MJSasha/mj-reader
Local source inspected: design-system/mjreader/MASTER.md, ReaderOptions.java and library-dark/library-light/settings/fold screenshots. MJReader itself was not modified or launched.

- Dark background #151622, surfaces #222331, foreground #F5F2F0, secondary #B8B5C1, active icons and progress #FFC46A. The remote focus outline is #FFD47A.
- Light background #FAF7F4, surfaces #F0EAE7, foreground #241C20, secondary #5D5256, focus and active controls #8D4920.
- Primary actions use a horizontal #FFBE55 → #FF7768 gradient with #1A171D labels and icons in both themes.
- Roboto regular/medium matches native Android UI type; license bundled in assets/Roboto_LICENSE.txt.
- Rounded poster cards use the full image, clear titles, metadata and actual history progress.
- Focus is an immediate tonal state and visible outline, without scaling/glow or ripple waves.
- TV adaptation keeps icon-only side navigation with accessible names and explicit player focus nodes.
- Player keeps transport icons and side settings; only appearance changes.
- Settings use grouped surfaces, inline remote-selectable options and shared themed controls.
- Display name/launcher/device labels are MJAnime. Upgrade package, protocol keys and signing identity stay stable.

Verification uses Flutter widget rendering and fake HTTP, video platform and native channels only. No device/emulator/live-account operations.


## Approved TV direction (1.7.0)

The user selected [this Cinema design board](design/cinema-reference.png). It is a visual reference, not an asset to render as app UI. Use real per-title API images, existing fonts and Material icons. Later explicit corrections take precedence over illustrative details in the board:

- Left rail: icons only, no visible text labels; preserve tooltip/accessibility names.
- Home hero: image to content edges, no rounded enclosing card or border. Heading at top, title/metadata/open action below.
- Darkening is local to the lower-left controls, not a full-height left scrim or a global/bottom-wide dimming of the image. Top and right remain bright.
- Horizontal carousels, no auto-rotation; one visible current focus.
- History follows last opening, not playback position; short OK opens detail.
- Episodes always have a permanent number plus caption.
- Search uses the actual OS input method; do not reproduce the illustrated key layout yourself.
- Existing filters, categories, related seasons, voices, frames and characters remain functional even when omitted from the illustrative board.

## TV refinements (1.8.1)

- Categories retain the continue-watching shelf when switching: their bounds and remote focus must not jump.
- Tabs use text and an active underline; focus keeps its outline. Episode voice/sort controls are compact, with no fixed gap between a short voice name and its arrow. Restart belongs next to the main play action.
- The home hero follows the focused title itself, even if absent from the current catalog. Artwork falls through that title's backdrop, screenshots and poster on missing/broken images; no unrelated title is substituted.
- The user's later correction allows a short 60 dp fade of the bottom image edge into the background. Preserve the bright upper/right image and the local lower-left control scrim; do not darken the whole image.


## 2E startup and launcher

- The 2E mark has three offset paw layers and a muted gray MJ monogram on graphite. The launcher uses mask-safe adaptive and monochrome versions, a circular fallback and a separate 320 × 180 TV banner.
- The native cover uses the same resting mark as the Android launch window. Paw layers shift diagonally and settle as light passes across the front. The cover fades when Flutter has a frame ready. A warm process and disabled system animations skip the custom cover.
