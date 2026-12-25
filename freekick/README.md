# Free kick

One playable free kick, 22 m out, made with the Rive CLI. All code is
AnimaScript and WGSL; there is no `.riv` file to open in the editor.

## Run it on Windows

In PowerShell, from the repository root:

    irm https://releases.rive.app/cli/install.ps1 | iex
    rive doctor
    rive freekick

The window shows the FPS in its stats strip. Make it phone shaped with
`rive freekick --viewport=390x844`.

## Play

- Pull back anywhere and let go. The arrow points away from the finger, and a
  longer pull is a harder shot.
- The ball ends up where the arrow points. Curve and trivela swing out wide
  first and bend back onto that line.
- The wheel picks curve, knuckle, power, chip or trivela. Each has its own
  colour for the shapes the kicker leaves behind and the flash of the strike.
- Left / Right switches the kicking foot, which also flips the bend.
- The tags at the top change the taker's hair (10 cuts), run-up (8, each with
  its own stance and strike) and celebration (16, or a surprise). Tap the right half for the next one,
  the left half for the one before.
- A goal ends in a short film with a camera of its own. Tap after any result,
  also during the film, to go again at once.

## Check it

    rive freekick --verify
    rive freekick --test
    rive freekick --bench=600 --gpu-times

## Files

| File | What it does |
| --- | --- |
| `main.as` | Turns of play, input, results |
| `physics.as` | Ball flight, spin, bounces (`physics_test.as` tests it) |
| `cast.as`, `actor.as`, `pose.as`, `body.as` | Players and their moves (`motion_test.as` checks the kick for jerks) |
| `runup.as` | The run-ups: pace, steps, bends, hops, habits |
| `party.as` | The celebrations: way, poses, slow motion, camera (`party_test.as` checks them) |
| `clip.as` | Curves through poses, and the springs that smooth them |
| `hair.as` | The haircuts and their colours |
| `stadium.as`, `net.as`, `fx.as` | Goal, crowd, grass, net, effects |
| `ghost.as` | The shapes left behind a fast kicker (`ghost_test.as` tests them) |
| `gfx.as`, `camera.as`, `shaders/` | 3D drawing, cel shading, ink lines, soft focus |
| `cine.as` | The camera of a celebration |
| `hud.as` | Wheel, foot switch, arrow, titles |
| `tools/paint.py` | Paints the backdrop into `art/` |

To repaint the backdrop: `pip install skia-python numpy scipy pillow`, then
`python3 tools/paint.py all`. The camera in `tools/paint.py` must match
`camera.as`.

Fonts are under the SIL Open Font License, see `fonts/OFL.txt`.
