# iPhone Duo

Same approach as Earmark and Mango (see ../earmark/docs/iphone-duo-testing.md for the simulator
toolchain, hinge control and per-display capture).

- `IPHONE_DUO_LAYOUTS` is set for the 27.1 and 27.2 SDKs in `project.yml`.
- The player's cover and controls are an `ArrangementView` (`.split`, ratio 0.5): one panel each on
  an open Duo; stacked on a phone or a closed Duo. The top bar sits outside it, because on a phone
  the arrangement stacks and would otherwise push the close button below the cover.
- The player opens full screen at regular width and on the Duo, so the split gets the whole display.
- Home switches to two columns at regular width: Shuffle All beside the season's mixes.
- Home's seasonal sky runs behind the vertical bar, closed and open, as it runs up behind the status
  bar on other iPhones. The page stays in the safe area; only the backdrop is widened, by the side
  safe-area insets (`readingSideInsets`), which are zero everywhere else. Left at the safe area, the
  sky and its string of lights stopped at a hard edge beside the bar.
- The scene is told what the bar covers (`SkyCover`). The far light, the weather, the string lights,
  the sleigh and the bat use the whole width. The moon and its stars, shooting stars, the rainbow,
  fireworks and butterflies keep to the open sky beside the bar, where they sit on a display that
  wide. Drawn to the display's edge the moon is 384 to 424 pt across and the closed Duo's camera is 400
  to 437 pt, at the same height. `SkyCoverTests` pins this.
- The sign-in screen's sky already covered the bar; its moon moved out from under it the same way.

Checked on the iOS 27.2 simulator (Xcode 27.2) on 2026-12-14, in the demo library:

- Closed (outer display 466 x 678 pt, bar 84 pt wide on the trailing side): the sign-in screen, Home,
  Library, Stats, Settings, Search, an album, an artist, a mix, Liked Songs and the player. Home also
  in dark mode, scrolled (the status items turn dark once the sky has scrolled away), and in a
  right-to-left layout (the bar stays on the right, and so does what the sky leaves clear).
- Open and book (inner display 951 x 669 pt): Home in two columns, and the player's split.

Not checked: a physical Duo, and the other screens in the open and book poses.
