# Changelog

## [10.0.0]
### Changed
- Sandboxed Secret Menu so turning cheats on won't overwrite your saved progress once locked again
- Improved UI and visual polish
- Improved audio and input responsiveness with smoother background music playback, better quick-press handling, and cleaner recovery when resuming the app or unplugging controllers

### Fixed
- Fixed screen slide glitches when entering or leaving Android Fullscreen gameplay
- Fixed Endless Mode softlock when canceling Second Chance Shield right after losing
- Fixed losing High-Tile Boosters or Coin Rush Tickets if the game closes before your first move
- Fixed Wireless Music Manager bugs with apostrophes, duplicate uploads, renaming the playing song, and non-English track names
- Fixed rare crashes from audio/vibration errors or corrupted song filenames

## [9.0.3]
- Tightened some screws and bolts with under-the-hood stability, input, and UI polish for a smoother experience

## [9.0.2]
### Added
- Added 6 new board skins: Obsidian, Blueprint, Carbon Fiber, Neon Grid, Brushed Brass, and Chess
- Added a new "You Can't Kill Me" achievement
- Added automatic marquee scrolling for overflowing Store item descriptions on low-resolution displays

### Changed
- Enhanced Wood and Marble board skins
- Rebalanced Store prices
- Reordered Store items
- Scoped 2x Coin Multiplier and Coin Rush Ticket bonuses strictly to gameplay score coins
- Updated interactive Tutorial slides and board examples

### Fixed
- Fixed Dog companions pill text contrast, border contrast, and optical label centering across all themes in the Store
- Fixed Customization board preview transition

## [9.0.1]
### Added
- Expanded Theme Studio with Grid Slots, Backdrop Effects, Tile Contrast, UI Accents, and new color styles
- Added live Theme Studio syncing in the Jukebox web manager

### Changed
- Small UI changes

### Fixed
- Fixed accidental button presses on Android and minor bug fixes

## [9.0.0]
### Added
- Added Theme Studio to design and save custom palettes in Customization
- Added option to open the Store directly from locked items in Customization
- Added encrypted game saves with integrity verification to protect progress

### Changed
- Improved Android touch response and haptic vibration
- Minor UI changes

### Fixed
- Fixed accidental swipes and virtual button presses on Android

## [8.0.4]
### Added
- Added 3-second audio countdown beeps and haptic rumble when time is running low in Time Attack
- Added variable jump height to the secret minigame based on jump button hold duration
- Added Current Coins and Total Coins Earned to the Statistics screen
- Added automatic marquee scrolling for long achievement descriptions to prevent cutoff text

### Changed
- Purchased boosters and powerups now activate in your next game instead of altering an ongoing session
- Restricted high-tile starting boosters to Classic mode to preserve balance across plus and arcade modes
- Disqualified high-tile booster runs from purity achievements (Untouchable, Zen Master, and Speed Demon)
- Disabled Second Chance Shield in No Mercy mode to maintain its challenge
- Stacked reward and coin pills vertically in achievement cards for a cleaner layout and more room for titles
- Lowered Tactician achievement requirement from 5 to 3 Undos and 3 Swaps
- Adjusted Speed Demon achievement target to 7 minutes
- Adjusted Coin Hoarder achievement to track lifetime coins
- Optically centered circular footer help buttons (A, B, X, Y) and coin icons
- Redesigned Pawprint theme with a warm cozy mocha and espresso palette
- Refined Matcha theme with serene Japanese tea ink typography and bamboo ceramic palette
- Fixed track text readability in Jukebox when playing songs are highlighted across all themes

### Fixed
- Fixed reverse undo animation for consecutive undos by pre-recording tile movement transitions
- Fixed Second Chance Shield accidentally clearing the Goose obstacle tile in Goose Mode
- Fixed Plus Mode undo powerups being blocked when global undo was disabled in settings
- Fixed minigame sounds continuing to play when audio was turned off in settings
- Fixed minigame high scores to safely use the main game save system and prevented lower scores from overwriting saved high scores
- Fixed Big Spender achievement not unlocking when purchasing companion mascots in the store
- Fixed store sorting canvas resolution and glitched sorting animation
- Fixed ghost Move D-pad prompt remaining visible for split second during Game Over transitions
- Fixed potential crash in Time Attack floating bonus text when display scale was uninitialized
- Fixed floating bonus time text contrast across all light and dark themes in Time Attack

## [8.0.3]
### Added
- Dynamic high refresh rate support (90Hz, 120Hz, 144Hz+) for much smoother animations and touch response on supported Android devices

### Fixed
- Fixed track file sizes displaying as undefined in the Jukebox web manager
- Fixed custom uploaded music tracks appearing locked, restoring the Edit and Delete buttons on Android
- Fixed storage indicator incorrectly showing 0 MB Free on Android

## [8.0.2]
### Added
- Now Playing banner showing song and artist info when a new track plays in Android fullscreen
- Button vibration toggle setting for Android virtual controls
- Smooth screen transitions for Pause and Game Over screens
- Animated footer controls transition on Pause and Game Over screens

### Changed
- Plus Mode now starts with zero powerups
- Improved vertical centering for footer button prompts in Android landscape mode
- Optimized gameplay and menu rendering performance by eliminating merge stutter and deferring disk writes

### Fixed
- Fixed companion dog running animation hitching
- Fixed store closing slide animation
- Fixed undo animation reverse play when tapping direction keys without moves
- Fixed audio stopping on app resume and prevented crash during background calls on Android
- Fixed CRT shader rendering during fullscreen mode transitions on Android
- Fixed virtual button remaining in pressed state when transitions are disabled in Android console
- Fixed companion pet floating after resuming on Android
- Fixed board grid start cascade transition scoping and preloaded achievement icons

## [8.0.1]
- Minor UI Improvements

## [8.0.0]
### Added
- Added standalone release builds for Android, Linux, and Windows
- Added Customization Hub to preview and equip themes, board skins, and companion pets
- Added new background music tracks from [Chosic](https://www.chosic.com/free-music/) by Luke Bergs, Purrple Cat, Ghostrifter Official, Sakura Girl, and Roa
- Added "Pearl" by [Kirara Magic](https://www.youtube.com/@KiraraMagic), used with permission
- Added smooth crossfade and selection pill morph transition for Text Size in Settings
- Added directional sweep transition for CRT shader toggle in Settings
- Added transition animation for store item sorting and filter cycling
- Display earned powerups in header subtitle below 2048
- Added support for non-Mali chipsets by removing hardcoded libmali loading, prioritizing system EGL drivers, and added execute permissions for launch script in muOS

### Changed
- Updated statistics screen with career metrics, games played per mode, and L1/R1 tab switching
- Updated Honk theme with high-contrast colors and dynamic circular pond water ripples
- Redesigned Ocean theme with maritime blue tiles and animated underwater effects
- Redesigned Forest theme tiles with a forest green progression
- New static icons for game modes
- Improved Now Playing footer equalizer animation
- Rebalance plus mode powerup milestone rewards

### Fixed
- Fixed Settings header text visibility in Cherry theme
- Fixed achievements not unlocking after playing Huge mode
- Fixed number visibility on 2048 and higher number tiles in Cosmic theme

## [7.0.1]
### Added
- Added smooth board cascade animation when starting or continuing a game
- Added animated pixel art sprite for Goose tile in Goose mode
- Added animated pixel art icons for all modes

### Changed
- Refined Arcade menu card layout with uniform title font sizing and improved BEST badge clearance

### Fixed
- Fixed delayed tile merge animation in Goose mode

## [7.0.0]
### Added
- Wireless Music Transfer: upload custom songs from Phone or PC over Wi-Fi
- Hidden Easter Egg mini-game by [SLAYKIN6_TTV](https://github.com/justaporter)

### Changed
- Cycle themes with Y (next) and X (previous) in theme selection
- Removed alternative merge animations

### Fixed
- Fixed timer and powerups not restoring when resuming a saved game
- Fixed Time Attack state when resuming a game
- Minor bug fixes and improvements

## [6.0.3]
### Changed
- Refined Secret Passcode description in Store

### Fixed
- Fixed first-launch game data extraction failure on Knulli in PortMaster
- Fixed launch crash on Rockchip devices by properly loading the Mali graphics driver

## [6.0.2]
### Added
- Display active game mode name on Pause and Game Over screens

### Changed
- Refined some achievement description

### Fixed
- Fixed coin counter and icon vertical alignment across Pause, Main Menu, and Store screens

## [6.0.1]
- Fixed unlocked achievements displaying as locked in achievements menu

## [6.0.0]
### Added
- In-game store and coins currency system to spend on powerups, boosters, cosmetics, and perks
- Second Chance Shield consumable to protect against game over by clearing a row or column
- 2x Coin Multiplier store perk to double all coins earned during gameplay
- Coin Rush Ticket consumable to trigger active coin frenzies and double achievement payouts
- Powerup restocks in store for Undo, Bomb, and Swap charges
- High-tile starting boosters to start fresh games with 128, 256, or 512 pre-spawned tiles
- Animated pixel-art Cat and Dog companions that react to gameplay
- 6 new themes: Cosmic, Cherry, Gold Luxe, Cyber Neon Grid, Synthwave 80s, and Pastel
- 5 decorative board skins: Wood, Bamboo, Glassmorphism, Marble, and Matrix
- Purrfect Run and Best Friend achievements with custom pixel-art icons
- Jukebox to listen to background music tracks with track seeking and animated equalizer
- Expanded soundtrack with more Lo-Fi background music tracks
- Pause menu perks HUD displaying active status of Shields, Multipliers, Coin Rush, and Boosters
- Smooth title glide and animated subtitle entrance when continuing into Endless Mode

### Changed
- Updated CRT shader with improved scanlines, phosphor mask, and curvature
- Tutorial page dots now match theme color and contrast
- Hidden DPAD movement hints on game over and victory screens
- Enhanced text contrast for locked and unlocked achievements across themes

### Fixed
- Fixed crash when returning to menu from a continued game

## [5.0.3]
- Forest Theme: Redesigned with a cleaner aesthetic, falling leaves, and ambient mist.
- Splash Screen: Updated exit animation with a radiant ripple effect.

## [5.0.2]
- Reordered achievements list by category
- Completely overhauled and polished all dynamic background themes for a premium visual experience
- Added dedicated Arcade Modes slide to Tutorial
- Improved line spacing and paragraph layout in Tutorial cards
- Fixed uneven outline border width around 2048 logo in Matrix theme
- Added animated theme name logo morph reveal in header when switching themes

## [5.0.1]
- Offline BGM Integration: Music tracks are now bundled directly in the game package.
- BGM Downloader Removed: Removed the download and delete option from settings.
- BGM Default State: Enabled background music by default.
- Tactician Achievement: Increased requirement to 5 Undos and 5 Swaps in a single Plus Mode game.

## [5.0.0]
### Added
- Background Music: lo-fi background tracks from multiple artists.
- Now Playing Footer Notification: A cross-fade track info reveal in the footer showing current track title, artist, and animated visualizer bars when a song starts playing.
- Pause Menu Integration: Skip music tracks directly by pressing L1 or R1 during pause state.
- High-Tier Achievements: Added 5 new challenge achievements.
- Premium Dynamic Themes: Introduced 5 new themes.

### Changed
- Unified Audio & Haptics settings: Grouped Sound Effects, Background Music, and Haptic Vibration together under a single "Audio & Haptics" settings sub-menu.
- Tutorial Navigation: Simplified footer button actions to B Exit and Y Switch Theme, mapping page navigation exclusively to D-Pad.

### Fixed
- Outline Clipping: Added rendering canvas padding to prevent menu selection pills and footer button outlines from getting cut off at certain resolutions.

## [4.0.4]
### Added
- Continue last played game: Added an option to directly continue the last active game session from the main menu.

### Changed
- Game selection overlay: Widened the game selection overlay to fully cover and hide the main menu footer element when open.

### Fixed
- muOS overlays: Properly initialize the stage overlay system and register the active foreground process to show volume and brightness indicators on muOS.

## [4.0.3]
### Fixed
- Menu Highlights: Corrected the vertical alignment and height of the selection highlight pill to perfectly center the option text and wrap descenders cleanly.
- Footer Controls: Added the missing D-Pad Navigate icon and label to the Arcade Mode selection screen footer.
- Key Badges: Resolved rendering conflict where key badges (DPAD, A, B) were drawn incorrectly as "Y" due to active scissor coordinates clipping canvas drawing operations.

### Updated
- Glyph icon

## [4.0.2]
### Added
- Smooth Edges: Made the splash screen logo, main menu logo, menu highlights, and all footer buttons look clean and smooth on handheld screens.

### Changed
- Controls Help: Updated the footer on the Achievements screen to show that you can switch tabs using the D-Pad.

### Fixed
- Button Centering: Fixed the alignment so that letters (like A, B, and X) sit perfectly inside their button circles.
- Menu Spacing: Adjusted the menu selection bar to have a cleaner height and perfectly balanced gaps above and below.

## [4.0.1]
### Added
- Dynamic particle burst effects for achievement toasts
- Force exit on quit to bypass deadlock

### Updated
- Demolition Expert achievement, Now it requires 10 Bombs to unlock

### Fixed
- Minor gameplay lag during first vibration

## [4.0.0]
### Added
- Added sound in game.
- Added Unified Settings Menu: Sound, Text Size, and other settings under a dedicated Settings sub-menu, simplifying and cleaning up the Main Menu list.
- Added new settings options:
  - Sound: On/Off
  - Gameplay Animation Speed: Choose between Slow, Normal, Fast, or Instant tile sliding speeds.
  - Screen Transitions: Toggle screen transition animations on/off.
  - Undo Limit: Set undo limits to 1-Move, Unlimited, or Disabled for Classic or Huge Mode.
  - Time Attack Max Limit: Set the Time Attack max limit to 30s, 60s or 90s.
  - Vibration: Toggle haptic rumble feedback on supported devices.
  - CRT Shader: Toggle retro curved screen curvature, scanline, and phosphor mask post-processing filters.
- Full Undo History Stack: Refactored the gameplay engine to support unlimited undos up to 100 moves.
- Added smooth sliding visual highlight transitions for card selection highlights on the game mode select menus, with bilinear color morphing and proximity-based icon/text blending.
- Unified Achievements & Statistics: Merged both screens into a single, clean tabbed dashboard with fluid slide transitions, tracking real-time player profile metrics (highest score, highest tile, total time played, games started per mode, moves, merges, power-ups, and undos) persistently.

### Changed
- Relocated Toast Notifications: Toast messages now pop up at the top of the screen instead of the bottom to prevent covering footer controls.

## [3.0.2]
- Canvas alpha blending overlapping fixed

## [3.0.1]
- Achivement section is now perfectly readable

## [3.0.0]
### Added
- Game Selection Mode: A newly designed, beautifully animated carousel menu screen for seamlessly selecting between Classic, Plus, and Arcade modes.
- Arcade Modes: Introduced a brand-new arcade mode with different game modes to play.
  - Time Attack Mode: A fast-paced new mode where you race against a 60-second countdown clock. Merge larger tiles (32+) to earn crucial time extensions.
  - Huge Mode (5x5): A spacious new board layout featuring a 5x5 grid for a more relaxed play style.
  - No Mercy Mode: A high-tension hardcore challenge where undos and power-ups are disabled, and two new tiles spawn after every single move.
  - Goose Mode: A chaotic fun mode where a silly animated Goose tile waddles around the grid, blocking a random empty cell and walking after every turn. Undos and power-ups are disabled.
- Arcade Achievements & Themes: Each arcade mode now has a dedicated achievement that unlocks an exclusive premium theme with dynamic animated backgrounds.
- Dynamic Backgrounds: Premium themes (Aurora, Nebula, Inferno, Honk, Matrix, Glitch) feature layered, animated background effects like aurora curtains, twinkling starfields, rising embers, water ripples, falling green digital rain, and cyberpunk glitch effects.
- Smooth Screen Transitions: Added crossfade transitions when navigating between screens.

### Changed
- Rebranded and renamed the game to "2048 Plus" across configuration files, launcher scripts, package layouts, and system headings.
- Redesigned and aligned the stacked "2048 PLUS" main menu and gameplay header logos.
- Plus Mode Balancing: Reduced the rate at which power-ups are awarded to make the gameplay significantly more strategic and challenging.
- Demolition Expert Achievement: Reduced the required bomb usage count from 10 to 4 in Plus Mode.

### Fixed
- UI & Stability: Implemented minor user interface enhancements and general bug fixes for a smoother, more polished experience.

## [2.0.2]
### Added
- Main menu heading logo: Re-balanced the main menu layout to include a beautifully styled, dynamically themed 2048 tile logo.
- Version tracking: The version number is now displayed on the About screen.

### Fixed
- Endless Mode layout: Fixed horizontal text overlap with the SCORE box in Large Text mode by dynamically scaling and shifting the label safely.

## [2.0.1]
### Added
- Tactile button animations: Buttons now physically press down when changing menus or unpausing for satisfying retro click feedback.
- Complete help footers: Rebuilt the bottom helper bars on all screens to show a complete list of every available control.
- Added new option to select theme

### Changed
- Spacious score boxes: Increased the SCORE and BEST box sizes in Large Text mode to give numbers plenty of breathing room.

## [2.0.0]
### Added
- Plus Mode: A brand new game mode featuring powerful power-ups like Swap and Bomb to help you get out of tricky situations.
- Achievements System: Added a comprehensive achievements system. Track your progress & view your completed achievements in the new dedicated Achievements menu.
- Themes System & Unlockables: Introduced a massive collection of 18 beautiful themes! Themes are unlocked progressively as you reach higher tiles.
- Dynamic Theme Transitions: Switching themes now features a gorgeous, buttery-smooth circular ripple animation.
- Tutorial: Added a step-by-step tutorial to help new players learn the ropes of both Classic and Plus modes.
- Text Size Options: You can now toggle between Normal and Large text sizes from the main menu for better readability on different screens.
- About Section: Added an About section in the main menu.
- ???: Perhaps a well-known secret sequence of buttons might reveal something special...?

### Changed
- The main menu has been fully restructured to seamlessly accommodate all the new features, modes, and settings.
- UI elements, message boxes, and overlays now perfectly scale and adapt depending on your selected text size.
- Improved rendering precision for the board grid to ensure perfectly symmetrical margins.

---

## [1.0.2]
- Dark Mode Support: Added a beautifully designed dark theme. You can now instantly toggle between the classic Light theme and the new Dark theme at any time by pressing the Y button.
- Interactive Pause Menu: Replacing the old confirmation prompt, pressing Start or Select now brings up a dedicated Pause Menu overlay. This allows you to easily Restart a fresh game, Resume, or cleanly Quit to the OS.

## [1.0.1]
- Added an "Endless Mode" indicator right beneath the 2048 title when you decide to keep playing after reaching the 2048 target tile. This matches the behavior of the original mobile version.

## [1.0.0]
- Initial Release
