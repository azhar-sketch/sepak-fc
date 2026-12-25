# Sepak FC in Rive: career, match, free kick and duels

A whole 3D match, eleven against eleven, set pieces, duels one against one or
three, and a career around them, made with the Rive CLI. All code is
AnimaScript and WGSL; `game.rml` only holds the artboard, the list of assets
and the two strings a career is kept in.

## Run it on Windows

In PowerShell, from the repository root:

    irm https://releases.rive.app/cli/install.ps1 | iex
    rive doctor
    rive freekick

The window shows the FPS in its stats strip. Make it phone shaped with
`rive freekick --viewport=390x844`.

## Play

### Full match

The game opens here. Two halves, about two and a half minutes of play. The
controls are those of Sepak FC:

| With the ball | |
| --- | --- |
| Tap a team mate | Pass; green arrows have a clear way, orange ones do not, grey ones are offside |
| Tap or hold the grass | Run there, or follow the finger |
| Tap your own man | A skill when someone is close, else a sprint |
| Swipe at goal | Shoot; a longer swipe is a higher shot, a bowed one curls |
| Swipe elsewhere | Through ball |

| Without it | |
| --- | --- |
| Tap the man on the ball | Tackle with the nearest man |
| Swipe at him | Slide tackle, with more risk of a foul |
| Tap or hold the grass | Send the nearest man there |

A touch while your pass is on its way waits for the man who gets it. Time runs
a little slower while you have to choose. After nine seconds without a touch
the team plays by itself. The button at the top right stops the match and
brings back the tags and the locker.

A referee follows the play and an assistant runs along each side line.

- **Offside** is judged when the ball is played: past the second-last
  defender, past the ball and in the other half. Throw-ins, corners and goal
  kicks are free of it. When the man offside goes for the ball the assistant
  puts his flag up, the referee blows, and the line is drawn on the grass.
- **Fouls** are blown and pointed. A slide, or a tackle from behind, is the
  most likely to bring a yellow card. A second yellow is a red, and so is
  bringing down a man who was through on goal. A man sent off walks away and
  his side plays on with one less.

### My career

The button under the name of the ground. Make a player (name, position, club,
number, looks) and live his years, as in Sepak FC:

- **Home**: the next match. PLAY goes there, home or away, in the second shirts
  when the colours clash. "Skip it" works it out without you. A season is ten
  league rounds and a cup; a cup match that ends level goes to penalties.
- **News**: Rizal Rahim, Sukan Harian, Pak Leman and the rest, with how sure
  they are.
- **League**: table, scorers, matches, squad.
- **City**: training (five penalties, corners, free kicks or duels, played for
  real), rest, food, boots, cars, homes. Behind him is the town with its
  shophouses and trains, and his own car; the mamak when he eats, his bed when
  he rests, and the inside of each shop. Training is on a training ground, with
  no crowd. The stadium is kept for matches and the end of a season.
- **Phone**: Shah the agent with offers, to sign, bargain over or refuse, and
  InstaBola. A move plays the signing film.
- **Me**: his numbers, his cups, his looks, the end of it.

`web/index.html` is a page that keeps the career: in the browser, and on
claude.ai in the player's own private document too. Put `rive.js`, `rive.wasm`
and `rive_fallback.wasm` of `@rive-app/webgl2` and `build/freekick.riv` (from
`rive freekick --publish=local`) beside it. In the preview window, and on a
`rive.to` page, a career lasts until the page is closed.

### From the match into the other scenes

The match stops for a moment, says what is on, and goes there by itself, with
the same players in the same shirts:

- a free kick of yours within 34 m of their goal: the free kick scene, taken by
  the man you picked in the locker;
- your man on the ball with one defender left, or three before him: attack
  1 v 1 or 1 v 3;
- one of theirs against your last man, or three of them against one or two:
  defend 1 v 1 or 1 v 3.

The result goes into the score, and the match goes on: kick-off after a goal,
the keeper's ball after a save, a goal kick after a miss, and who won the duel
has the ball. Between two duels there are at least 17 seconds of play. Other
free kicks are taken on the pitch.

### Sound

The crowd rises as the ball nears a goal, and goes quiet for the whistle.
Sound starts at the first touch. The button with the loudspeaker, under the
tags, turns it off and on.

### Free kick

- Pull back anywhere and let go. The arrow points away from the finger, and a
  longer pull is a harder shot.
- The ball ends up where the arrow points. Curve and trivela swing out wide
  first and bend back onto that line.
- The gold tag changes the scene: full match, free kick, attack 1 v 1 or
  1 v 3, defend 1 v 1 or 1 v 3.
- The wheel picks curve, knuckle, power, chip or trivela. Each has its own
  colour for the shapes the kicker leaves behind and the flash of the strike.
- Left / Right switches the kicking foot, which also flips the bend.
- The tags at the top change the taker's hair (29 cuts), run-up (8, each with
  its own stance and strike) and celebration (16, or a surprise). Tap the right half for the next one,
  the left half for the one before.
- In a club's shirt you are one of its players. The strip above the sheet, or
  the Player tag, goes through the ten outfield players; in the match he takes
  his own place among the eleven. Home town has no real club, so there the tag
  picks a haircut. A club always meets another club in the match.
- The shirt on the left opens the locker: six kits, short or long sleeves or a
  tight inner sleeve, tape on the left wrist, the right or both, and full,
  medium or short socks. Drag the player to turn him. The other team changes
  to blue when yours is red.
- A goal ends in a short film with a camera of its own. Tap after any result,
  also during the film, to go again at once.

### Duels

1. Tap to start. You run at each other, then time slows down.
2. Read the sign and the other man's body, and pick one of eight moves on the
   wheel. Each sign has one best answer, and a few that may work. The first
   time, the best one is lit.
3. A ring closes on the ball. Tap when it gets there: a perfect or good tap
   saves a move that could have failed, but not a wrong one.
4. On the ball: get past, then pull back and shoot before the time is up. In
   1 v 3 you must beat all three, with less time for each.
5. Against it: win the ball. In 1 v 3 it breaks to the next attacker until you
   have stopped all three. One mistake and he is through on your goal, and only
   the keeper can help.

After a mistake the result says what would have been right.

## Check it

    rive freekick --verify
    rive freekick --test
    rive freekick --bench=600 --gpu-times

## Files

| File | What it does |
| --- | --- |
| `main.as` | Turns of play, input, results |
| `career.as` | A career, without a picture: calendar, table, form, money, news, offers, and the text it is kept as (`career_test.as` lives through years of it) |
| `careerhud.as` | The pages of a career |
| `store.as`, `game.rml`, `web/index.html` | How it is kept between visits |
| `piece.as`, `piecehud.as` | Penalties, corners and shoot-outs on the pitch of the match (`piece_test.as`) |
| `match.as` | The match itself, without a picture: positions, passes, shots, tackles, keepers, restarts, clock (`match_test.as` plays eight of them) |
| `chance_test.as` | When the match goes to another scene, what comes back, and eight whole matches with both |
| `pilot.as` | What a finger does in a match (`pilot_test.as` tries every touch) |
| `officials.as` | Where the referee and his assistants run, and what they signal (`rules_test.as` tests offside, cards and the three of them) |
| `refview.as` | Their black kit, flags, cards and signals |
| `matchview.as` | The twenty-two bodies, the camera over the play, the film of a goal |
| `film.as`, `filmhud.as` | The screen before a match, the film of a match day (bus, police, fly-over, team sheets, tunnel) and the film of a new signing (old locker, airport, press, contract signed with a finger, tunnel, cups, giant shirt); the second file writes on top (`film_test.as` tests shots, odds and grounds) |
| `sets.as`, `props.as` | Where the films are shot: street, airport, press room, locker, boards; and the bus, police car, cups, trolley and shirt in them |
| `town.as` | Where he goes in a career: the town, the mamak, the boot shop, the showroom, the hall with the cups, the training ground (`town_test.as` checks them) |
| `grounds.as`, `signs.as`, `tools/signs.py` | The home of each club, modelled after the real one: Stamford Bridge, Etihad Stadium, Anfield, Old Trafford, Emirates Stadium, and a home ground of our own; and every word on their walls |
| `game.as`, `matchhud.as` | A match from kick-off to the last card; score, arrows, map, statistics |
| `arena.as`, `tools/turf.py` | Stadium and crowd of the match, and its painted grass |
| `physics.as` | Ball flight, spin, bounces (`physics_test.as` tests it) |
| `cast.as`, `actor.as`, `pose.as`, `body.as` | Players and their moves (`motion_test.as` checks the kick for jerks) |
| `runup.as` | The run-ups: pace, steps, bends, hops, habits |
| `party.as` | The celebrations: way, poses, slow motion, camera (`party_test.as` checks them) |
| `duel.as` | The duels: rules, who runs where, their camera (`duel_test.as` plays every sign) |
| `moves.as` | Signs, tricks and tackles: what beats what, poses, the way of the ball |
| `loose.as` | What keeps the bodies from looking stiff, on top of every pose: weight on one leg, a back that bends, arms, hands and head that swing late |
| `gait.as` | Running, standing off, and going smoothly from one to the other |
| `duelhud.as` | The wheel of eight, the sign, the closing ring |
| `clip.as` | Curves through poses, and the springs that smooth them |
| `hair.as` | The haircuts and their colours |
| `kit.as` | The kits, sleeves, tape and socks (`kit_test.as` tries every mix). Club colours over patterns of our own, with badges of our own and no real crests or sponsors |
| `roster.as` | The clubs' elevens (season 2026/27, line-ups of December 2026): name, number, skin, hair and hairline, beard (13 kinds), brows, eyes and lids, lines, freckles, height, boots, and the bones: eight outlines of a face, jaw, chin, cheekbones, brow ridge, nose, lips, ears. The faces are drawn by hand from traits, not from photographs. `roster_test.as` checks that all 55 are there, differ and can be built |
| `locker.as` | The sheet they are picked from |
| `stadium.as`, `net.as`, `fx.as` | Goal, crowd, grass, net, effects |
| `ghost.as` | The shapes left behind a fast kicker (`ghost_test.as` tests them) |
| `gfx.as`, `camera.as`, `shaders/` | 3D drawing, cel shading, ink lines, soft focus |
| `cine.as` | The camera of a celebration |
| `hud.as` | Wheel, foot switch, arrow, titles, sound button |
| `sound.as`, `sounds/` | The crowd and every other sound |
| `tools/sounds.sh` | Makes `sounds/` from the recordings of Sepak FC in `../bunyi2` |
| `tools/paint.py` | Paints the backdrop into `art/` |
| `tools/badges.html` | Draws the six badges of `art/badges.webp`, 256 pixels each |

To repaint the backdrop: `pip install skia-python numpy scipy pillow`, then
`python3 tools/paint.py all`. The camera in `tools/paint.py` must match
`camera.as`.

Fonts are under the SIL Open Font License, see `fonts/OFL.txt`.

The recordings are CC0; who made them is in `sounds/KREDIT.txt`.

The names and likenesses are of real people and the clubs are real clubs. That
is fine for playing at home; to release the game, get permission or change them.
