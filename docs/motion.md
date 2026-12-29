# Motion in Bukuresipi

Notes on how the app moves, and why each choice was made. Code references are clickable from the repo root.

## 1. Anchored mask reveal (the floating sheet)

**Where:** `showBaseSheet` → `_FloatingSheet` in `lib/core/widgets/base/sheets.dart`.

Not for forms: a sheet you type into and save (a name, a review, a reason) is Material's standard sheet
(`showBaseSheet(floating: false)`), which rises with the keyboard as people expect from an edit sheet.

### The idea

A normal bottom sheet **slides**: the whole card starts below the screen and travels up. Every pixel moves.

An anchored mask reveal does not move the card. It **changes how much of the card you can see**:

```
 slide (Material default)            anchored mask reveal (ours)

  t=0     t=0.5    t=1               t=0      t=0.5    t=1
                  ┌─────┐                              ┌─────┐
                  │ A   │                              │ A   │
         ┌─────┐  │ B   │                     ┌─────┐  │ B   │
         │ A   │  │ C   │                     │ B   │  │ C   │
 ───────  │ B  │  └─────┘            ───────  │ C   │  └─────┘
 (below) ─┴─────┴─ (edge)            ═══════  └─────┘  ═══════  ← anchor line
                                     (nothing)
```

- **The anchor**: an invisible line 12 dp above the screen's bottom (above the home bar). The card's bottom edge is
  on that line from the first frame to the last. It never moves.
- **The mask**: the rounded card shape. Its top edge moves up and its sides spread out from the center as it opens;
  both fold back in on close. The bottom edge stays on its anchor line.
- **The height** leads the reveal. The width stays fully open while at least 40% of the height remains, then folds
  smoothly toward the anchor over the last 40%. On open, the width spreads from the anchor during the first 40% of
  the height reveal, then stays at the same dynamic limit: available screen width, capped at 640 dp. The content is
  pinned to the bottom center, so rows appear from the bottom up as the card grows. The last row is visible first;
  the title arrives last.

Other names you'll find for the same family: *clip reveal*, *wipe reveal*, *mask transition*, *grow from anchor*.
iOS's Dynamic Island, context menus and the App Store's card expansion all grow from a fixed point or edge instead
of flying in from the screen's edge.

### Why it feels good

1. **Nothing important moves.** Your eye was on the button you tapped near the bottom; the place it looks stays still.
2. **Less motion = calmer.** The card unfolds from a fixed anchor instead of travelling in from the screen edge, so
   the animation reads as "opening", not "arriving".
3. **It's reversible in the same shape.** Close = the top and sides fold back to the anchor. Drag down and the card
   follows your finger, so the gesture and the animation are the same thing.

### How it's built (Flutter)

The whole trick is `Align(widthFactor:, heightFactor:)`:

```dart
Align(
  alignment: Alignment.bottomCenter, // content pinned to the bottom
  widthFactor: (open * drag / 0.4).clamp(0, 1), // width changes only while height is below 40%
  heightFactor: open * drag,         // leads: grows upward from the anchor line
  child: content,
)
```

- `Align` with `widthFactor: 0.4` makes itself 40% as wide as its child. `bottomCenter` spreads that width from the
  center while keeping the bottom edge on its anchor.
- `Align` with `heightFactor: 0.4` makes itself 40% as tall as its child. `bottomCenter` keeps the child's bottom on
  the box's bottom, so the child's top overflows out of the box.
- The parent `Material` (`clipBehavior: Clip.antiAlias`, radius 28) is the **mask**: it clips what overflows, and its
  rounded top corners travel with the edge.
- The whole card sits in `Align(bottomCenter)` with padding, so its **bottom is the anchor line**.
- `open` = the route's animation through `CurvedAnimation(easeOutCubic, reverse: easeInCubic)`: it opens fast and
  settles softly, and closes by accelerating away (things leaving should not linger).
- `drag` = a second controller for the finger: `drag.value -= dy / height`. Release past 30% or with a fling
  (> 700 px/s) → close; otherwise it springs back to 1.

The same open-and-drag progress drives both dimensions. The width follows it only below 40% height: it widens during
the first part of opening and narrows during the last part of closing, including when the user drags the sheet.

### Things to study next

- `ClipPath` with a custom path: the same reveal with any shape (a circle growing from a button = *circular reveal*,
  Android's `ViewAnimationUtils.createCircularReveal`).
- `SizeTransition(axisAlignment: 1)`: Flutter's built-in version of the same `heightFactor` idea.
- Spring physics (`SpringSimulation`) instead of curves: see the nav bar below.

## 2. Hero flights (a photo flying between pages)

**Where:** `lib/core/widgets/hero_motion.dart` (the shared path), used by `CoverAppBar` (a Home card → the recipe's
or saved place's header; the route fades instead of the standard fade-forwards, `_flightPage` in `app_router.dart`) and `PhotoHero` /
`showPhotoDialog` (thumbnail → full photo).

A `Hero` is two widgets with the same `tag` on two pages. On push, Flutter hides both, puts a copy (the *shuttle*) in
the overlay, and moves it from the first one's rect to the second's along the route's animation.

What we change from Flutter's default:

| | Flutter default | Ours | Why |
|---|---|---|---|
| Path | `MaterialRectArcTween`: curves in an arc | straight line | a photo going to the top of the screen should go there, not swing out |
| Pace | linear with the route | `easeInOutCubic` | it lifts off gently and lands gently; linear looks mechanical |
| Corners | whatever the shuttle has | morph in step (`heroPace`) | the card's 11 dp corners (or an avatar's circle) round off into the page's square edge |
| Length | the route's (was 380 ms) | 480 ms push / 420 ms back; viewer 420 / 360 | under ~400 ms an eased flight reads as a jump |

**Both ends must pass the same `createRectTween`.** A push uses the destination's, a pop the source's: give only one
side and the flight differs each way.

### The first-open stutter, and its fix

While a flight is in the air, Flutter does **not build** the destination Hero's child: it shows an empty box of its
size. The real child (the screen-wide header, the full-size photo) is built only when the flight lands. A photo seen
for the first time then has to be decoded at that size *at the moment of landing*: a blank frame or two, then the
photo pops in. Afterwards it's in the image cache, so only the first open stutters.

So we decode ahead:

- **Recipe header**: `ShareFill.warm(context, photo)` (`share_image.dart`) runs `precacheImage` with the exact provider
  `Image.memory(cacheWidth:)` builds (`ResizeImage(MemoryImage(bytes), width:)`), when the page is first built, which
  is the first frame of the flight. The decode happens during the 480 ms flight.
- **Photo viewer**: `showPhotoDialog` awaits `precacheImage` for both the shuttle's `MemoryImage` and the viewer's
  `ExtendedMemoryImageProvider` (different classes = different cache keys) *before* pushing. It costs a few
  milliseconds before the flight starts, and the flight itself is never blank.
- The shuttle always shows the **card's** already-decoded picture (`CoverAppBar.cardShuttle`), never a fresh one.

Rule of thumb: *anything a flight lands on must already be decoded.*

## 3. The nav bar shrink (spring)

**Where:** `FloatingNav` in `lib/features/home/presentation/widgets/floating_nav.dart`, driven by `HomePage._onScroll`.

- Shrinks to 88% after 24 dp of scrolling in either direction (a jitter does nothing).
- Comes back 0.5 s after the scroll *stops*, not on scroll-up or at the top.
- Moves with a `SpringSimulation` (`stiffness 220`, damping ratio `0.82`: a touch under critical, so it settles with no
  visible bounce) instead of a curve. A spring keeps the current **velocity** when the target changes mid-way, so
  shrink → grow → shrink never jerks. That's the main reason iOS motion feels "smooth": springs, not durations.

### The active chip flows like water

**Where:** the same file, `_Flow` (the physics) and `_ChipPainter` (the drawing).

The chip is not one box sliding: its two ends move on their own springs.
- The end facing the move **leads** (`stiffness 700`, ratio `0.8`: quick, almost no overshoot).
- The other end **trails** (`stiffness 260`, ratio `0.68`): it follows slower, overshoots ~5% and comes back.
- So on a tap, the chip stretches towards the tab. The tail catches up, squeezes a little as it lands and relaxes:
  a drop of water, not a sliding box. About 0.35 s in all.
- Stretched, it **thins** as 1 / sqrt(length): at twice a tab's length, ~70% as thick. Squeezed, it keeps the bar's
  thickness. Its ends are drawn inside the bar.
- **Dragged:** the end facing the move stays exactly at the finger (no lag under it), and only the other end flows
  behind, as a drop pulled along. Which end leads comes from the target's side of the chip's middle, so a finger's
  small step back never swaps them. Let go, and both ends spring on from their current speed.

How it stays smooth:
- **One ticker steps both springs** (semi-implicit Euler, 4 ms steps) towards a target that may move every frame. A
  `SpringSimulation` restarted on each finger move starts again from its time 0 each frame, so the chip stood still
  until the finger lifted.
- After a dropped frame the springs catch up with the clock (no capped step, which would leave the chip behind).
- The chip is **painted** (`CustomPaint` with the springs as its `repaint`) on its own `RepaintBoundary`: no rebuild,
  no layout, and the bar and its icons are not repainted while it moves. During a drag the tabs rebuild only when
  another tab lights up.

## 4. The map sheet becomes the page (full)

**Where:** `MapSheet` in `lib/features/places/presentation/widgets/map_sheet.dart`.

Over the last 10% of the screen height before full, three things follow the sheet (and the finger), all from one
value (`_header`, 0 -> 1):
- The map behind the floating back button and search bar fades to the sheet's paper colour (a band from the screen
  top to the sheet's top at full, under its round corners too; it never takes a tap).
- The sheet's top corners go from 20 to square.
- Its shadow fades out.

At full, the bar and the sheet read as one page, the bar floating on paper with `spaceM` above the sheet's handle
(the map page passes `top: belowBar - 12 + spaceM`). No timer and no curve: it is tied to the sheet's height, so a
drag back down undoes it at the same pace. On a wide screen the side panel becomes a flat paper column to the top.

## 5. Steps inside one sheet

**Where:** `SheetSwitcher` and the floating sheet's `AnimatedSize` in `lib/core/widgets/base/sheets.dart`; used by
the "+" sheet (`add_sheet.dart`: Paste a link, Receipt and Meal go on to their next step in the same sheet).

Never close a sheet to open the next one: the card would fold away and grow again for what is one task. The sheet
stays; its content changes, and the card's top edge moves to the new height (the same edge as the open reveal, so
the bottom never leaves its line). The choreography is wolt_modal_sheet's pagination (350 ms):

```
 0      50     150                   300   350 ms
 |------ height: fastOutSlowIn -------|
        |-out-|                                 old step fades (linear)
               |------- in -------------------| new step fades (linear)
        |------- slide: 30% of the width, fastOutSlowIn ------| both move left: forward
```

- **No double exposure.** The old step is gone before the new one shows; a plain cross-fade overlays two lists of
  text, which reads as a smudge.
- **The height moves from the first frame.** Only the new step sizes the sheet (the old one is laid over it,
  `Positioned` on the bottom line, clipped by the moving edge), so the edge never waits for the fade.
- **The slide says "forward".** Small (30%) and mostly hidden by the fades: felt more than seen.

- **Back** (`SheetStepTitle`'s arrow, `SheetSwitcher(forward: false)`): the same choreography mirrored: the menu
  comes back from the left, the step leaves to the right.

smooth_sheets does the same job with a `Navigator` inside the sheet (each step a route, the height lerped between
the routes' sizes, Android's fade-forwards page transition); worth it when the system back gesture must step back
too. Ours: the arrow steps back; the system back, a tap outside and a drag down close the sheet.

## 6. The medal that spins

**Where:** `SpinningMedal` and `new_badges.dart` in `lib/features/achievements/presentation/widgets/`.

One flat drawing, made solid: the same hexagon drawn seven times in dark metal through its thickness (the edge), the
face in front, a plain metal back with the date behind, all turned by one angle in perspective.
- **Swipe** = the angle follows the finger; let go and a spring carries it on to the nearest side at the finger's speed.
  A tap turns it over. It always settles flat, so it is never left edge-on.
- **The light comes from the turn**, not a timer: a band crosses the face as the angle grows, and none is there at rest.
- **New badge:** the medal turns once as it arrives (1.1 s) with one small burst of confetti (2.2 s), then all is still.
  With "remove animations" the medal is just there, with no confetti.

## Reduce motion

With the system's "remove animations" on (`MediaQuery.disableAnimations`), the floating sheet, its steps and the nav
bar jump to their end state and the sign-in pages' book page flip is skipped. The hero flights and the photo viewer still animate (not done
yet).

## Page transitions

Every page opens with Android's standard fade-forwards (`FadeForwardsPageTransitionsBuilder`, the theme's
`pageTransitionsTheme`). Only the sign-in pages (login, register, forgot password and the email-link pages under
`/auth/`) turn like a book (`BookPageTransitionsBuilder`, `_page(book: true)` in `app_router.dart`): the cover of the
notebook, nowhere else. A photo opened from a card fades so its hero flight reads (section 2).
