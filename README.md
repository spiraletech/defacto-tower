# DEFACTO TOWN — OIL WORLD R01
Experimental native iPhone branch. C++20 world logic, Swift/UIKit and SpriteKit presentation, original procedural artwork. No HTML, web view, network dependency, or model inference. Previous HAKUI source files and screenshot are not included. Native geometry, palette, and scripted dialogue are experimental.

CI regenerates the PNGs using Pillow. The macOS job compiles a device ARM64 executable, checks its architecture, validates the plist, and packages a standard IPA for personal signing. Download the successful run's DEFACTO_OIL_R01_iPhone artifact, unzip, and open the unsigned IPA in AltStore with AltServer reachable. Physical iPhone execution remains to be confirmed. The public standard runner is intended to avoid additional expense; no paid runner, developer subscription, or signing secret is used.

Controls: tap tiles to walk, tap residents or their buttons to approach and talk, Next/Done to advance, Close to dismiss, Center to center the camera. Player position and dialogue visit count are saved locally. Scripted interactions, not live AI.

## SOUL R02.1 — Start menu and local archive
Experimental branch from verified OIL WORLD R01.2; same bundle identifier to support an in-place update when signed with the same account. Continue resumes the saved tile; New World archives the previous world (up to 20, then refuses rather than deleting). SAELIS Archive stores private manually entered project notes (up to 200, 500 characters each), conversation counts, and the most recent 100 encounter timestamps per world. Legacy position and visit counts migrate from R01 without deleting the old keys. Invalid or unsupported saves are retained and writes are blocked. No actual AI, ChatGPT memory integration, external automation execution or synchronization. Notes are local app data, not commands. Removing the installed app may erase local saves. No real project data is bundled or published.

## DEV MODEL R03 — approved world blueprint
EtherTech and SafeHouse signs; street-facing chip rack and soda display, YUM! mock cinema poster. No persistent in-world HUD. Tap tiles to walk and residents to talk; hold the world for 0.8 seconds to return to title and access the local archive. Existing memory format and C++ tile geometry unchanged. Snack stand and buildings are decorative, not yet enterable or transactional. Procedural sprites approximate the approved reference; no external AI integration.

## myetechxo — GENESIS R01 / CARTRIDGE
Development candidate from R03.1. Shared footprint definition in Sources/WorldLayout.def: headquarters 67% original depth, kiosk 78% (retains both occupied tile centres). Front anchor, door scale, YUM orientation, local save key and bundle identifier preserved. Original random stream retained for unrelated sprites. Native IPA size gate: 1 MiB for this visual-only milestone. No new furniture, rooms, chat, networking or live intelligence in this candidate. Physical frame-time, memory and visual checks remain required. Future open-ended NPC chat, read-only repository context and authenticated internet access remain separate milestones.

## THRESHOLD R02
Tap either headquarters entrance to approach and enter an independent, empty 6x6 interior. Tap the small exit threshold to return to the matching exterior entrance. Room position is stored in an optional field compatible with R01 saves. Outdoor NPCs remain unchanged and are not simulated indoors. No furniture or new chat engine. Native regression includes 100 round trips and location reload; physical visual and performance verification remain pending. FEATHER 1 MiB gate retained.

## CARTRIDGE R03 — exterior-only experiment
Original handheld RPG-inspired front-gabled EtherTech and low hipped teal SafeHouse, 55% of R03.1 depth (previously 67%), fewer windows, clean silhouettes, unchanged front anchor and 110px door clearance. Lower kiosk roof/body; approved YUM orientation preserved. Generator asserts identical occupied tile centres to THRESHOLD R02. Existing interior renderer, door hit testing, navigation APIs and save format unchanged. No furniture/chat/emotes/network changes. FEATHER 1 MiB gate retained. Art approval requires device test.

## FLOORPLAN R03.1
Exterior HQ shells are square 2.96x2.96 world units, proportional to the existing 6x6 interior. Exterior door at 5/12 across the facade corresponds to interior exit x=2; existing exterior approach tiles (2,4) and (8,4) retained. Outdoor collision changes to 3x3 HQ footprints, with side passages open. The existing room geometry, room save field, transitions and chat are unchanged. A previously saved outdoor tile that is newly blocked will fall back to the existing starting tile on load. Furniture remains absent. Physical approval pending; FEATHER 1 MiB gate retained.

## FACADE R03.2
Sign-only art correction: both HQ plaques follow the actual front-wall projection and are centered on their existing room-aligned doors. Mounted dark plaque, gold trim, measured text fit and clearance from wall edges, roof and door lintel. Floorplans, room renderer, collision, portal positions, YUM poster, sprites and memory remain unchanged. FEATHER 1 MiB gate retained. Physical sign readability remains to be reviewed.
