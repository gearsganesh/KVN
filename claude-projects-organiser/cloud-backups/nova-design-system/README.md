# NOVA

NOVA is the interface of a 720 × 720 retro handheld (an R36 Ultra clone running ArkOS). It is an EmulationStation theme plus a boot logo and loading screens that share one look: a near-black screen with a faint grid, one soft cyan glow, thin cyan rules, and white Lato Bold type. It should feel quiet, precise and a little futuristic, with the games as the only bright things on screen.

NOVA is an original brand. Never use console-maker names, logos, button symbols or trade dress (no PlayStation, PS5, Xbox or Nintendo marks), and never add another brand's lettering to NOVA surfaces.

## Where it lives

| Surface | Source file | Notes |
| --- | --- | --- |
| Theme | `F:\themes\NOVA\theme.xml` | EmulationStation format v7, built on the Base-Text structure |
| Backgrounds | `F:\themes\NOVA\assets\bg.png`, `systembg.png` | 720 × 720 PNG, see the Screens assets |
| Font | `F:\themes\NOVA\Lato-Bold.ttf` | the only face the theme loads |
| Boot logo | `H:\logo.bmp` | 720 × 720, 24-bit BMP |
| Loading screens | `F:\launchimages\loading.jpg` / `.gif` / `.ascii` | 640 × 480 JPG, 400 × 300 GIF |

## Content fundamentals

- **Uppercase for names, sentence case for prose.** System names are forced uppercase (`forceUppercase`). Descriptions stay as written.
- **Spaced capitals for system words.** Bitmap labels are letter-spaced capitals in a monospace: `N O V A`, `NEXT-GEN  HANDHELD`, `LOADING`. Use this for one or two words only.
- **Few words.** The empty state is "No Information Available". No exclamation marks, emoji or marketing language.
- **The brand name is always `NOVA`**, in capitals, alone. On the system view it sits bottom-centre in `steel`; on list views bottom-right in `cyan`.

## Visual foundations

- **One ground.** Every screen starts on `void`, crossed by 1px `grid` lines every `space-grid` (45px). The grid is texture and stays near-invisible.
- **One glow per screen.** A radial glow from `glow-core` out to `glow`: top-right on list views, centred behind the carousel on the system view. Never two glows, never a coloured gradient.
- **Cyan is for lines and live values, not fills.** `cyan` draws the 4px `edge-bar` across the top of list views, the active segment of the 3px header `rule`, the page indicator, the clock and the system info. Large cyan fills appear only on the cover and in bitmaps.
- **Rules show position.** A rule is a `track` line with a cyan segment. The header rule runs from x 22 to 698 at y 91, with its first 139px cyan. The system-view indicator is a 400px `track-light` line (x 160 to 560, y 599) with a centred 120px cyan segment.
- **Square corners.** All bars, rules, the selector and the menu use `radius-none`. Round shapes belong only to the ring mark (`radius-ring`).
- **No shadows.** Depth comes from the glow and from `panel` behind menus.
- **Selection is a tinted bar.** The focused gamelist row gets a full-width `selector` bar (cyan at 18%, `row-select` tall) and its text turns `white`. Other rows stay `muted`.

## Colour

| Role | Tokens |
| --- | --- |
| Ground | `void`, `grid`, `panel`, `edge-glow` |
| Glow | `glow`, `glow-core` |
| Accent | `cyan`, `selector`, `cyan-ring` (bitmaps only) |
| Lines | `track`, `track-light` (never text: under 3:1) |
| Text | `white` (focused) > `ink` (primary) > `body` (prose) > `muted` (inactive rows); `steel` for the small brand tag |

Every text token passes 4.5:1 on `void` and `panel`; the lowest is `muted` at 7.8:1 on `panel`. There is one colour theme on purpose: the device screen is always dark.

In `theme.xml`, colours are written as hex without `#`, with an optional alpha byte: `46C8FF`, `46C8FF2E`.

## Type

One face: **Lato Bold** (`fonts/Lato-Bold.ttf`), used for every theme element. EmulationStation sizes fonts as a fraction of screen height, so the token px values are for the 720px screen:

| Style | theme.xml `fontSize` | px at 720 | Used for |
| --- | --- | --- | --- |
| `carousel-logo` | 0.1 | 72 | system name in the carousel when no logo image exists |
| `system-name` | 0.04 | 29 | list-view header; also system info and clock |
| `brand-tag` | 0.04 | 29 | NOVA tag on list views (0.036, 26px, on the system view) |
| `menu-title` | 0.039 | 28 | menu items and titles |
| `list-item` | 0.032 | 23 | gamelist rows, `lineSpacing` 2.1 |
| `menu-small` | 0.029 | 21 | menu footer and small text |
| `description` | 0.025 | 18 | game description, empty state |

The spaced monospace `spaced-label` and the 0.35em-tracked `wordmark` appear only inside bitmaps (boot logo, loading screen), never in the theme.

## Layout

Positions use EmulationStation's normalised coordinates (0 to 1 of the 720 screen).

- **List views** (basic, detailed, video): header text at (0.03, 0.035); gamelist at (0.015, 0.17), 0.6 wide and 0.70 tall; preview video centred at (0.776, 0.388), max 0.347 × 0.46; description at (0.605, 0.685), 0.347 × 0.183; NOVA tag right-aligned at (0.78, 0.915).
- **System view:** full-screen horizontal carousel, one logo at a time (`logoSize` 0.9 × 0.425); NOVA tag centred at y 0.905.
- **Menu:** `panel` background, `ink` items, `cyan` footer.
- **Clock:** top-right at (0.48, 0), 0.5 × 0.058, `cyan`.
- **Hidden on purpose:** genre, rating, developer, publisher, last played, play count, release date, thumbnail, and the help bar (`fontSize` 0, moved off-screen). List screens show only name, art and description.

## Iconography and marks

There is no icon set. The help bar is hidden, so no button glyphs are drawn. The only mark is the **NOVA ring**: two broken concentric cyan rings with a white slash through the centre, glowing on `void` (see `assets/Screens/nova-boot-logo.png`). The loading screen uses the same rings as a spinner, with the inner arc in white. Use the bitmaps as they are; do not redraw the mark.

## Components

The cards are static HTML renditions of the theme's elements at device pixel sizes: Header, Gamelist, Detail panel, System carousel, Menu and Clock. They show how each element should look; the source of truth on the device is `theme.xml`.

## Not synced

- The help bar, carousel logo images and per-system art are not part of the theme yet.
- `loading.gif`, `loading.mp4` and `loading.ascii` were not imported; `loading.jpg` stands in for them.
- Components are hand-written from `theme.xml` and the background bitmaps, not an EmulationStation build.
