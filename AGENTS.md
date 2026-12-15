# Truffle — agent guide

> `CLAUDE.md` is a symlink to this file.

Truffle is an iOS music player for Plex (SwiftUI, iOS 26+, no dependencies). It exists because
Plexamp's CarPlay is crowded and its shuffle isn't random. The home screen and the car show only
what gets used: Shuffle All, Liked, the season's mixes, playlists and the library.

## Non-negotiables

- **Shuffle All is a true shuffle.** `ShuffleWalk` is a uniformly random order over every song,
  one round before any repeat, saved across launches. Nothing weights it: not ratings, plays,
  popularity or artist spacing. (Plex's server-side "smart shuffle" does all of those, which is
  what drove Adam off Plexamp's random.) `ShuffleWalkTests` checks uniformity with chi-square.
  **Its queue never goes round.** The queue is only as long as the top-up has reached (`PlayerEngine.runway`
  songs ahead, five more at a time), so `PlayQueue.indexForNext(endless:)` returns nil at its end and Next
  waits for the top-up (`advanceWhenToppedUp`). With Repeat All left on it used to wrap to the first song
  queued whenever a few quick skips outran a top-up on a slow connection, which replayed the songs the drive
  started with (Adam's truck, 2026-11-21; `DEMO_SLOW_MS=1500` and `-TruffleScene shuffle -TruffleSteps 9`
  show it). Starting an endless shuffle turns Repeat All off, and the repeat button there only offers
  Repeat One. A fetch that fails puts its positions back in the round.
- **Only buttons Adam uses.** No stations, no lyrics, no library switcher on screen (the library is
  picked automatically; Settings has the picker only when the server has several), no promos.
- **Never log a token or a full stream/artwork URL** (those carry `X-Plex-Token`). Log paths.
- **Test runs against Adam's real server play muted** (`-TruffleMute YES`) and stop before 90% of a
  song, so tests don't add plays to his history (the seasonal mixes read it).

## Layout

```
Truffle/
  App/        TruffleApp, AppEnvironment (composition root shared with CarPlay)
  Plex/       PlexClient (server), PlexAccountClient (plex.tv PIN sign-in, resources),
              ConnectionPicker (home network > remote > relay, raced), PlexQuery, PlexModels, Keychain
  Models/     Track/Album/Artist/Playlist, AppSettings
  Library/    MusicLibrary (+Browse, +Mixes, +Edits), ShuffleWalk, Seasons, Mixes, LibraryStore
  Playback/   PlayerEngine (two AVQueuePlayer decks: gapless preload, crossfades in shuffles), PlayQueue and
              Crossfade (pure rules), DataSaver (+ NetworkCost), Buffering (+ WeakSignal), Silence (the car log's line for
              a stretch with no sound), Loudness, PlexReporter (timeline),
              NowPlayingController, ArtworkCache, SongCache (songs saved for the car), AudioSessionManager
  CarPlay/    CarPlaySceneDelegate, CarPlayInterface (Home grid, Playlists, Library: a grid of letters, each
              opening its artists, then Recently Added; Now Playing: back 15, heart, repeat, and the album name
              opens the album), CarLetters, CarAutoplay, CarLog
  Demo/       DemoServer + DemoLibrary: "Take it for a spin", the invented library served on 127.0.0.1
              from inside the app (a port of scripts/demo_server.py; assets in Resources/DemoLibrary)
  Views/      Root, SignIn, Home, Library, Search, Player, Settings, Components, Seasonal (the backdrop,
              its sky events, the props resting on Home's cards)
  Intents/    App Intents (Shuffle All, Liked, a mix, a playlist), App Shortcuts, MixCatalog (mixes by id),
              IntentPlayback (starts them through PlayerEngine, like Home and the car)
  Siri/       SiriKit's INPlayMediaIntent, handled in the app: MediaSearchResolver, PlayMediaIntentHandler,
              SiriSetup (vocabulary, permission) and the AppDelegate that hands Siri the handler
  Widgets/    MixesWidgetView, compiled into the app too so tests can draw it
TruffleWidgets/ the widget extension: Home Screen widget (small, medium) and a Control Center control
TruffleTests/ shuffle uniformity, query encoding, decoding, seasons, mixes, queue, loudness, connections
TruffleUITests/ the accessibility audit of every screen (`make a11y`)
scripts/      demo_server.py + demo-catalog.json + make-demo-covers.swift (a stand-in Plex server),
              appstore.py (App Store listing), testflight.py (uploads, groups, Xcode Cloud runs),
              asc.py (bundle ID), render-store-screenshots.py, generate-art.py, plex_mix.py, render-icon.swift
marketing/    store screenshots: raw captures (raw/iphone, raw/ipad), framed sets, screenshots.json
```

## Build / run / test

`project.yml` is the source of truth: edit it, then `xcodegen generate` (`make gen`). The project
file is committed. Use the dedicated "Truffle" simulator (iPhone 18 Pro, iOS 27.2); its UDID is in
`build/.sim-udid` after `make sim`.

```bash
make test                 # unit tests
make demo-library         # covers (Swift) + audio (ffmpeg) into ./demo-library (gitignored)
make demo-server          # stand-in Plex server on :32499 (needs demo-library)
make demo                 # build, install, launch against the demo server
```

The demo server answers the requests Truffle makes the way PMS 1.43 does, so the whole app (mixes,
history, likes, playlists, artwork, streaming) runs without a Plex account. Screenshots for anything
public come from it, never from Adam's library. It can also be a bad connection: `DEMO_SLOW_MS=1500` answers
the library late, `DEMO_AUDIO_KBPS=270` sends songs at that rate (one link, shared by every song being sent),
`/demo/network?profile=3g` changes it while a song plays, and `DEMO_FLAC=1` serves the songs as FLAC
(about 335 kbps; the AAC ones are 97), which is what Adam's library is and buffers nothing like AAC in MP4.
`DEMO_FLAC=cd` makes them the size of a CD rip (about 990 kbps, 20 MB a song).

The app carries the same library inside it: "Take it for a spin" on the sign-in screen starts
`DemoServer` on 127.0.0.1, and that's how App Review gets in (they have no Plex server). Its history runs
up to today, where the Python server's ends on 2026-10-29. **When Truffle starts asking the server for
something new, teach both demo servers to answer it**, or the demo, and App Review with it, breaks.
`-demo.active YES` launches straight into it; Sign Out leaves it. The demo saves that flag itself, so don't
launch it on the "Truffle" simulator (signed in to the real server): the next plain launch resumes the demo.
To undo, delete `demo.active` from the app container's `Library/Preferences/com.vanities.truffle.plist`;
never Sign Out there, which clears the real sign-in.

Debug switches for playback: `-settings.crossfade 6`, `-settings.dataSaver YES`, `-TruffleCellular YES` (acts
as if on cellular), `-TruffleBufferHands off` (the buffering rules only log, to measure against), and
`-TruffleScene crossfade|crossfade-cut|album`, which jump near the end of a song so the
transition shows in the logs within seconds. Taps from simulator automation often don't land; use these.

## Testing against Adam's real server

Adam approved testing with the Plex sign-in stored on the NAS (2026-10-30). Do it like this:

1. Fresh state: `xcrun simctl uninstall <udid> com.vanities.truffle; xcrun simctl keychain <udid> reset`.
2. Launch with `-TruffleMute YES`, tap Sign in with Plex. Debug builds log the PIN's link code
   (`[auth] pin code`, not a token).
3. Approve it from the NAS, inside the `plex` container, without printing the token:
   `PUT https://plex.tv/api/v2/pins/link` with `code=<link code>`, `X-Plex-Token` from
   Preferences.xml (`PlexOnlineToken`) and `X-Plex-Client-Identifier` = the server's
   `ProcessedMachineIdentifier` (so no new device shows up on the account). Truffle's polling picks
   up the token and closes the browser sheet.
4. Never print `/status/sessions` raw: the server names Truffle's session `token=<token>`.

## Plex API notes (checked against PMS 1.43.5, 2026-10-30)

- Comparison filters go in the parameter name, with `>`/`<` percent-encoded and `=` literal:
  `viewedAt%3E=…` works, `viewedAt%3E%3D…` is a 400 (`PlexQuery`).
- `forwardUrl` with an app scheme (`truffle://`) makes app.plex.tv/auth skip the sign-in form and land
  on watch.plex.tv. Don't send one; polling handles it.
- Loudness (`gain`, `loudness`, `albumGain`) is only in `/library/metadata/{ids}`; lists leave
  streams out. The player fetches details for the next few songs.
- `sort=id` gives a stable order where new songs append, which is what makes `ShuffleWalk`'s
  positions survive library growth. `sort=random` is fine for sampling mood pools.
- Moods live mostly on albums (`album.mood=`); `,` is OR. Plex's photo resizer is `/photo/:/transcode`.
- An artist's albums: `/library/sections/{id}/all?type=9&artist.id={artist}`. `/library/metadata/{artist}/children`
  answers the studio albums only: no EPs, singles, live albums, compilations or soundtracks (Four Tet, with one
  live album and one compilation, came back empty; checked 2026-11-16). `/allLeaves` does have every song. List
  answers carry no `Format`/`Subformat`; to tell the kinds apart, filter with `album.format=` / `album.subformat=`
  and the tag ids from `/library/sections/{id}/format?type=9` and `/subformat?type=9`. Both demo servers leave
  the EP ("A Low Tide Christmas", `"format": "EP"` in the catalog) out of `/children` the same way.
- Data Saver's transcode: `GET /music/:/transcode/universal/start.m3u8?path=%2Flibrary%2Fmetadata%2F<id>&…&protocol=hls&musicBitrate=192&session=<per song>`
  answers an HLS multivariant playlist with one 182 kbps variant at `session/<session>/base/index.m3u8`;
  `GET /video/:/transcode/universal/stop?session=` ends it (`PlexClient.transcodeURL`). `start.mp3` ignores
  byte ranges, so HLS it is. It needs `X-Plex-Client-Profile-Extra=add-transcode-target(type=musicProfile&…)`
  as one escaped value: without it PMS answers 400 now and then ("No conversion profile found for protocol
  hls"). The variant and its MPEG-TS segments answer without the token. A transcode that fails plays the
  original instead; two in a row rest Data Saver for 5 minutes (`TranscodeHealth`). Stopping a session that
  never started is a 404. The demo servers serve each song as one segment (moov first, or AVPlayer can't
  read it) and turn down a request without the profile; `-TruffleTranscodeFails YES` (in-app) and
  `DEMO_TRANSCODE_FAILS=1` (Python) turn them all down, to watch the fallback.
- On Adam's network the plain `http://<LAN IP>:32400` address answers first; the `*.plex.direct`
  names may not resolve at home, which is why `PlexServerInfo` adds the plain address.

## Seasons

`Library/Seasons.swift` decides what's seasonal right now: the season, a moment on top (Halloween,
Thanksgiving, the holidays, New Year, Valentine's, St. Patrick's, the Fourth of July), colors, greeting,
particles, `Decor` (moon, pumpkins, snow caps, sleigh, fireworks, rainbow, butterflies, wind, sunbeams,
aurora, bats, shooting stars) and the mix's moods. The Fourth only shows where `Locale.current.region` is the US or a US territory; elsewhere early
July is summer.

`Views/Seasonal/` draws it. Everything moving runs on one clock, `SeasonalTimeline` (30 fps), stopped when
effects are off, the screen sets `seasonalInView` false (Home: scrolled away, or the player on top), another
tab or page is on top, or the app isn't active; Reduce Motion gets a still frame without the occasional
events. The sky is one `Canvas` per frame (`SeasonScene`), a pure function of time. Those events
(`EventSchedule`) are too: Santa about once a minute, fireworks now and then, a rainbow, gusts of wind, a
bat past the moon, shooting stars. `SeasonScene+Atmosphere.swift` has the wind (a gust's push is
`EventSchedule.runningCount`, which only climbs, so leaves never snap back; blown off one side, they wrap
round out of sight), the spring sunbeams, the winter aurora, the bat and the shooting stars. The pumpkins
and snow on the cards (`seasonalPerch`) sit inside the cards' buttons and never take taps.

The glows (`Glows.swift`) ease, never blink, and `GlowTests` fails any frame-to-frame jump: the string
lights run like a light controller (`LightShow`: twinkle, chase, slow fade, waves, color by color, 15 s
each), and the jack-o'-lantern's candle (`Candle`) swells, dims and flickers. The candle tints two masks
cut from the drawing (`generate-art.py glow`, run by `props jackOLantern`); a test checks they still sit
on its carved face.

Debug launch arguments: `-TruffleDate 2026-12-15T19:00` fakes the date; `-TruffleFlyby YES`,
`-TruffleFireworks YES`, `-TruffleRainbow YES`, `-TruffleGust YES`, `-TruffleBat YES` and
`-TruffleShootingStar YES` start that event two seconds in and repeat it every 14 seconds, for captures.
A date whose theme uses another app icon raises iOS's "You have changed the icon" alert, and the
animations pause behind it: launch twice before recording. Art: `scripts/generate-art.py mixes <key>` (covers, in `Mixes.xcassets` for the widget's sake), `props <key>` (pumpkins,
the sleigh), `glow` (the candle's masks) and `record-moments` (the app icon's holiday outfits: drafts in build/art, then `--install` adds the dark renders and writes `AppIcon-<Moment>`; list new ones in project.yml). gpt-image-2 has no transparent output, so props are drawn
on a flat color and keyed out.

## Siri, Shortcuts and widgets

Everything starts music through `IntentPlayback`, which waits for the library on a cold start (an intent
can wake the app), puts the car on Now Playing if it's connected, then makes the same `PlayerEngine` call
Home or the car would.

- **App Intents** (`Intents/`): Shuffle All, Liked, Play a Mix and Play a Playlist are
  `AudioPlaybackIntent`s, so the system runs them in the app's process even from the widget, and starts
  music without opening the app. `TruffleShortcuts` gives Siri, Spotlight, Shortcuts and the Action button
  their phrases with no setup ("Shuffle all in Truffle", "Play the Halloween Mix in Truffle"). Mixes are
  named by place (`moment`, `season`, `lastYear`…), so a widget button drawn in October plays whatever the
  moment is when tapped; other holidays and seasons are `theme.<key>` and play out of season on request.
- **SiriKit** (`Siri/`): "Play … on Truffle" for anything in the library arrives as `INPlayMediaIntent`,
  handled in the app (`application(_:handlerFor:)`, which iOS only calls for multi-scene apps; CarPlay
  makes Truffle one). `MediaSearchResolver` matches names from the saved lists first and asks the server's
  search for songs: your playlists beat mixes, then artists, albums, songs. "Play some music" is Shuffle
  All. A playlist plays from the top unless Siri heard "shuffle"; one over 1,000 songs shuffles by position
  anyway. A song plays on into its album. Siri needs permission, asked once when the library is ready in
  the foreground, never in the demo (store screenshots and App Review start there).
- **Widget** (`TruffleWidgets/`, `Widgets/`): small is Shuffle All in the season's colors; medium adds
  Liked and the season's mixes with their covers (`Resources/Mixes.xcassets`, in both targets). It shares
  the season and intent sources with the app and needs no App Group: nothing it shows comes from the app.
  The one cost is the hemisphere: it can't read Settings, so it goes by the time zone. The Control Center
  control runs Shuffle All.
- The extension's `IntentRunner` only logs: if `[widget] … ran in the widget extension` ever shows up,
  an intent lost its `AudioPlaybackIntent` conformance.

Debug: `-TruffleSiri "Road Trip"` asks the handler the way Siri would, and `-TruffleIntent moment` (a
`MixCatalog` id) runs the mix intent, three seconds after launch; watch the `siri` and `intents` log
categories. The simulator can't take Siri requests or add widgets from a script. `WidgetTests` draws both
widget sizes for a few seasons; run the tests with `TEST_RUNNER_TRUFFLE_RENDER_DIR=<folder>` to keep the
PNGs.

## The car: starting, saved songs, the car log

Music can start in the car three ways, and none is guaranteed:
- **The car screen opens Truffle.** CarPlay connects the template scene only when Truffle comes up on the
  car's screen (Apple: "when it launches your app"), not when the car connects, so a car that opens to Maps
  or Home never runs `CarAutoplay`.
- **iOS or the car sends Play** to the last app that played (`NowPlayingController`), often to a cold
  background launch with no scene. Apple doesn't document it; on iOS 27 it rarely happens.
- **The Resume shortcut** (`ResumeIntent`): picks up the queue, or Shuffle All. Adam's reliable path is a
  Shortcuts automation, When CarPlay Connects → Resume, set to run immediately.

`CarLog` (Settings → CarPlay → Car Log) writes down each of these plus background launches, the audio
going to the car, and how long until sound ("Sound 0.4 s after Play command, from the phone") or that none
came within 45 s and what the player was stuck on. It survives relaunches, unlike the unified log, so ask
Adam to share it when a drive didn't play.

It also writes down every silence during a drive (`Silence`, from `PlayerEngine.noteSilence`): "Silent 11 s
mid-song (0:08 in, song 1 of 6): streaming the original on cellular; moved to the lighter stream; 2 of the
next 5 saved". A song that stops mid-way is written from 1 s, a slow start from 3 s, and a wait still going
at 30 s gets a line then, in case the app never sees it end. Pause commands, other audio taking over (a call,
Siri) and the speaker going away each get a line too, so a pause someone made can be told from a song that
ran dry. Until 2026-11-26 the log only timed how a drive starts: "that pausing thing while driving is still
happening" came with three drives in the log that all started in under 2 s, and nothing about the pauses.

`SongCache` saves the song playing (or paused) and the next five to Caches, through a background
URLSession: pausing in the car and walking into the house still saves tomorrow's song,
and a saved song plays with no server at all. Each download may use cellular unless Save Ahead on Cellular is turned
off (Settings, CarPlay; on by default since 1.5.0, Adam's call on 2026-11-26, though every song skipped past
is data spent; it stands down while Data Saver is on). Never in Low Data Mode.

**On cellular the player eats first** (`PlayerEngine.playerHasWhatItNeeds`). AVPlayer loads the song playing and
the one readied behind it by itself, as fast as the connection allows, and that alone carries a drive through
a dead zone as long as those two songs. Saving is for the songs after them, and it only runs while the player
has both of its own in hand to their ends, nothing is waiting to play, and the signal isn't too weak for
originals (`WeakSignal`); otherwise the downloads are suspended (`SongCache.yield`). The song readied next is
never saved while the player streams it (that fetched it twice). A song saved after its stream was readied is
readied again from the file (`onSaved`). The first version saved alongside the player, and in the simulator
a drive with it on had more silence than with it off: LTE then a dead zone, 3.6 s against 0 s; 3G, 12.5 s
against 8.4 s (`scripts/road_test.py`, 2026-11-26, CD-size FLAC, one run each).

`scripts/road_test.py "0:lte 150:dead 570:lte 600:end" --save-ahead YES` is a drive in the simulator: an
album streams as if on cellular (`-TruffleScene road`) while the demo server's connection changes under it
(`/demo/network`: 5g, lte, 3g, edge, dead, or a rate; one link shared by every song, so a stream and the
downloads behind it compete as they do on a phone). It prints the car log and the silence it adds up to.
Use `DEMO_FLAC=cd` songs (the default there, about 990 kbps): the small ones are in the player's hands whole
before a slow connection can matter, and every drive looks fine. The simulator has no cellular, so the
per-download permission itself has not been seen to work on a phone. Downloads go one at a time, current song first, and a song
that's playing as a stream isn't downloaded as well until it's paused: four at once plus the stream used to
share the connection. `makeItem` plays from disk when the file's there; a saved file
that fails is deleted and the song streams. Least recently used goes first past 1 GB; signing out clears it;
the demo never saves (its server lives in the app). A download that fails reconnects and tries once more
(the queued URL may be the public address from the drive home). Playback waits only for an address
(`waitForAddress`), not for the lists to reload. While playing, saving waits 3 s after the last skip, so a run of skips downloads
only where it lands; paused, it saves at once. A skip while waiting for an address moves the one pending load
(to the new song, from 0), rather than queueing another.

Debug: `-TruffleScene car` runs the car's connect path; with `-TruffleServerURL` (the demo server, whose
machine id isn't the in-app demo's) songs save from the simulator too. Watch `[cache]` and `[carlog]`.

A resume writes where it picked up ("song 8 of 15, 1:30 in, endless shuffle, repeat off"), so a drive that
starts on the wrong song can be read back. A debug build's container comes off Adam's phone with
`xcrun devicectl device copy from --domain-type appDataContainer --domain-identifier com.vanities.truffle`
(`Library/Application Support/Truffle/car-log.json` and `player.json`, the saved queue); the unified log needs
`sudo log collect`.

## Buffering

AVPlayer decides when a stream starts (`automaticallyWaitsToMinimizeStalling`), and `Buffering` steps in for
the three waits that cost the most. While the current song waits, `PlayerEngine.watchBuffer` samples it twice
a second and logs `[buffer]` lines with what it saw:

- **start**: a few seconds are in and more is arriving at 1.3 times the speed it plays, so
  `playImmediately`. Each early start on a song asks for twice as much in hand.
- **lighter**: it's arriving slower than it plays. The song carries on from where it is as Plex's 192 kbps
  stream (Data Saver's transcode, whether or not Data Saver is on; the player says WEAK SIGNAL), and so do
  new songs for 5 minutes, then 10, then 20 (`WeakSignal`), until a new network or server address.
- **reconnect**: nothing arrived for 10 s (bytes count, not only buffered time). Find the server again and
  load the song from where it was, twice a song at most. It never skips the song: with no signal every song
  would go the same way.

Measured in the simulator against `scripts/demo_server.py` (2026-11-21), which is the only place this has
run; none of it has been on a phone on a real weak signal yet:

- A FLAC arriving faster than it plays (1.3, 2 and 5 times) starts in 0.5 s with or without the rules.
- A FLAC arriving at 0.8 times its bitrate plays 10 s and runs dry. Left to AVPlayer it stays silent until
  about a fifth of the song is in hand. With the rules it moves to the lighter stream after 4 s. The demo's
  transcode is one whole-song segment, so its restart is slower than a real PMS's short segments.
- An AAC song in an MP4 whose index is at the end reports nothing buffered while it downloads, and sat
  silent 19 s arriving at five times its bitrate. Bytes are the only sign of life there, which is why
  `reconnect` counts them: a first version that didn't kept reloading a healthy download.

`loadedTimeRanges` is the measure for FLAC; `accessLog()` has no indicated bitrate for it.

Two faults `scripts/road_test.py` found on 2026-11-26, both with a 7 minute dead zone after 2.5 minutes of LTE:

- **A song readied next that fails must not stay readied.** In a dead zone its request times out
  (AVFoundationErrorDomain -11800, about two minutes in). The queue player drops a failed item when the song
  playing ends, moves on to nothing, and the music stayed stopped for good, signal or no signal. Every readied
  stream's status is watched now (`readiedItemChanged` readies it again every 8 s), and a second after a
  song ends `moveOnIfStranded` loads the next one if nothing took over. The drive then goes silent only
  for what's left of the dead zone (206 s of it) and plays within a second of the signal's return.
- **The rate is only measured while the song is arriving** (`Buffering.Sample.arriving`). Measured across the
  dead zone, the first half second after the signal came back read as 0.1 times the song's speed, and the
  player moved to the lighter stream for five minutes on a good LTE connection.

## Conventions

- Swift 5 language mode, `SWIFT_STRICT_CONCURRENCY = complete`; `@MainActor @Observable` models,
  Sendable value types and actors off main. Fix concurrency warnings, don't silence them.
- Logging: `os.Logger` categories in `Logger+Truffle.swift`, `[scope]`-prefixed, timed with `Stopwatch`.
- UI is native iOS 26+ Liquid Glass. Colors come from the season (`SeasonTheme`); keep hit targets
  ≥ 44 pt, this is used in cars.
- CarPlay refuses a push past five templates for an audio app (an exception, not an error). Tabs, a letter,
  an artist, an album and Now Playing is all five, so everything goes through `CarPlayInterface.push`, which
  returns to the tabs first when the stack is full; `showNowPlaying` goes back to Now Playing when it's
  already underneath. The car's screens can't be scripted in the simulator: check them in a car.
- The player pulls up a sheet (`AppRouter.playerPage`, `PlayerPage`): the "Playing from" name opens that
  playlist, album, artist or Liked (a shuffle or a mix Truffle made has no page, so it opens the queue), and
  the song's name, artist and album are one button for its album. The sheet is the same `AlbumView` /
  `PlaylistView` the Library pushes. `PlayShuffleButtons(source:)` turns Play into Pause while that source is
  what's playing. Add to Playlist and the editor present from whatever is on top (`appSheets(onTop:)` on the
  root, the player and that sheet): from the root alone they silently did nothing under two sheets.
  `-TruffleScene playerAlbum|playerPlaylist` opens it; add `-TruffleThenEdit YES` to open the editor from it.
- The scrubber says how much of the song is in hand (`PlayerEngine.bufferedFraction`, `playsFromPhone`): a paler
  stretch of the track, and between the two times "ON THIS PHONE", "BUFFERED 42%", or the percent beside WEAK
  SIGNAL / DATA SAVER. Rows mark songs saved on the phone with a small download arrow (`TrackRow.isSaved`).
- A mix card with no hand-picked playlist behind it (`curatedPlaylist(for:)` is nil) wears an AUTO badge on
  Home: Truffle draws it from mood tags or play history. It's made once and kept (`SavedMix`,
  `MusicLibrary.madeMix`, `mixes-<section>.json`): a season's or holiday's mix for the year, This Time Last
  Year for the week, Night Drive until it's made again. Tapping a mix on Home plays it and opens its page
  (`MixView`, or the playlist for a hand-picked one) with the songs as drawn and Regenerate, which draws again
  without touching what's playing. The player's "Playing from" opens the same page. Shuffle All and Album
  Roulette are never kept. `-TruffleScene mix` opens the page; `-TruffleThenRegenerate YES` redraws it.
  The seasonal-mix skill makes the hand-picked ones on the server (2026-11-26: Thanksgiving 2026, Christmas
  2026 and New Year 2027 joined Halloween 2026).
- Artists and Albums carry an A to Z index down the right edge (`IndexBar`, `IndexLetters`): only in name,
  title or artist order, with 40 or more rows and no filter typed, so the demo's short lists never show it
  (look at it on a real library). It files by Plex's `titleSort`.
- Covers: `AlbumTile` with no width fills its grid column; only Home's shelves pass one. The cover on top of
  an album or playlist is `headerCoverSize()`, measured by `measuresHeaderCover()` on the page (a fixed frame:
  `containerRelativeFrame` in a List row made the audit call the text under it clipped). Rows and the mini player keep their small covers.
- iPhone Duo: the player is an `ArrangementView` split under `IPHONE_DUO_LAYOUTS` (27.1+ SDK), Home
  goes two-column at regular width, and Home's seasonal sky runs behind the vertical bar while the moon
  and whatever else is placed against the words keep to the open sky beside it (`SkyCover`). The album
  grids on Library and an artist's page run under the bar too (`runsUnderVerticalBar()`: three columns
  closed, six open), with rows, headings and captions kept beside it; the Albums page does not. See
  docs/iphone-duo.md.

## Accessibility

`make a11y` runs Xcode's accessibility audit (`TruffleUITests`, its own `TruffleAccessibility` scheme) on
every screen of the demo, in light and dark with Increase Contrast off and on, at the default text size
and the largest. It takes about 20 minutes on its own "Truffle A11y" simulator (`build/.a11y-sim-udid`),
never the signed-in one. Findings print as `[a11y] <screen>: <kind> "<label>"`. Without Increase Contrast,
the system's own gray text only "nearly passes", which is reported but doesn't fail; with it, nothing may.
A finding that isn't Truffle's to fix gets a narrow `Waiver` with its reason; don't widen one to quiet a
real finding. `TEST_RUNNER_TRUFFLE_DATE=2027-04-12T09:00` audits another season, `TEST_RUNNER_TRUFFLE_DUMP=1`
prints each screen's accessibility tree.

- **Contrast:** text, links and controls wear `theme.tintColor`, the season's accent deepened on light pages
  and lifted on dark ones until it reads (4.5:1, 7:1 with Increase Contrast; `ContrastTests`). Gradients and
  art keep `accentColor`. A button filled with the tint labels itself in `onTintColor` (white or black).
  White words on season colors or art sit on a shade (the Shuffle All card, mix cards, the sign-in screen).
- **Larger Text:** no fixed font sizes (`@ScaledMetric` for the big rounded ones). Row and tile text is one
  line at the regular sizes and unlimited at the accessibility sizes (`lineLimit(1, atAccessibilitySizes: nil)`);
  fixed-height cards drop their height there, the player and sign-in scroll, the mix shelf stacks. The mini
  player is a bar: it stops at xxLarge and shows the Large Content Viewer.
- **VoiceOver and Voice Control:** decoration is hidden; icon buttons have plain labels and, where a person
  might say something else, `accessibilityInputLabels`. State is a value or trait, not a different name (the
  heart is "Like", selected). The scrubber is one adjustable element (15 seconds a swipe). Toasts are announced.
- **Reduce Motion:** the seasonal clock stops, the drifting gradients hold still, card presses dim instead of
  springing, and the player's cover fades instead of scaling.
- **Without color:** the playing song shows a waveform, repeat sits in a circle when on, the album's artist
  link gets a chevron.

## Releasing

- `MARKETING_VERSION` lives in project.yml's project-wide settings (then `make gen`), so the widget
  extension always matches the app. 1.2.0 (build 13) was the first release, approved and released on
  2026-11-01: 1.0.0 was pulled from review before it started, and 1.1.0 (build 12) came back on 2026-10-31
  with "Guideline 2.1 - Information Needed - New App Submission", so the same version was renamed 1.2.0 and
  resubmitted. Once a version is approved, App Store Connect refuses new builds that carry its number, so
  bump `MARKETING_VERSION` right after an approval, not before (a fix for a rejection ships under the same
  number). `appstore.py`'s `VERSION` names the version `setup` edits (creating it if there's none open),
  and renames it to.
- Xcode Cloud workflow "Default", like Earmark's: every push to `main` archives an App Store build that
  lands in TestFlight. Xcode Cloud numbers builds itself, from 1. The workflow lives in App Store
  Connect, not in this repo; the first one has to be created from Xcode (Integrate → Create Workflow),
  because the API can't create an Xcode Cloud product.
- The listing: `uv run --script scripts/appstore.py setup` (idempotent), `screenshots marketing/iphone`,
  `screenshots marketing/ipad`, `attach-build`, `submit`, `cancel` (pull it back out of review), `release` (only for a version held with
  `RELEASE_TYPE = "MANUAL"`; the default, `AFTER_APPROVAL`, puts an approved version on the App Store by itself,
  so submitting is the last step and nothing goes to review that isn't ready for everyone), `accessibility [--publish]` (the store page's Accessibility labels, from `ACCESSIBILITY`;
  VoiceOver and Voice Control stay off until they're checked on a phone), `status`. App Privacy ("Data Not Collected")
  can only be set on the web.
- App Review's messages are only in App Store Connect (the app's App Review page, or the App Store Connect
  iPhone app); the API has no Resolution Center. Answers go in `REVIEW_NOTES` (`appstore.py review`), files
  only App Review sees go up with `review-attachment` (App Review Information → Attachment), and `submit`
  resubmits a rejected submission (marks its rejected items resolved, then submits it again). For a new
  app, Apple asked for a screen recording from a physical device that starts by launching the app from the
  Home Screen and shows the sign-in, plus purpose, audience, setup, external services, regional
  differences and third-party material; `REVIEW_NOTES` answers those in Apple's numbering. For an update,
  `REVIEW_NOTES` leads with what changed and where to see it in the sample library, and keeps those
  answers after it (1.3.0, submitted 2026-11-16, with no recording attached, approved and released by
  2026-11-21; 1.4.0, build 18, submitted 2026-11-21 and live by 2026-11-23; 1.5.0, build 21, on the App
  Store by 2026-12-14; main is 1.5.1).
- Store screenshots come from the demo server. Launch a debug build with
  `-TruffleScene home|mixes|player|albums|icons` on a 6.9" iPhone (1320x2868) and a 13" iPad
  (2064x2752) simulator, save captures to `marketing/raw/{iphone,ipad}/`, then
  `uv run --script scripts/render-store-screenshots.py`. A fresh simulator's first launch shows iOS's
  "You have changed the icon" alert, which UI automation can't dismiss; relaunch.
- `make testflight` archives and uploads from this Mac, for when Xcode Cloud isn't an option.

## Apple setup

- Bundle ID `com.vanities.truffle` is registered (ASC API, `scripts/asc.py`). The App Store Connect
  app record ("Truffle: Music Player for Plex") can't be created through the API (403 "apps does not
  allow CREATE"); Adam made it on the web.
- CarPlay audio is enabled on the App ID (in the developer portal; the API rejects that capability type).
- Siri (`com.apple.developer.siri`) has to be enabled on `com.vanities.truffle`, and the widget extension
  is its own App ID, `com.vanities.truffle.widgets`, with no capabilities.
- Public TestFlight link: https://testflight.apple.com/join/ZXeFFhZM (the External group).
