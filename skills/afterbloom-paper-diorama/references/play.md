# Bringing the style into a game

Use the parts that apply to the brief. These are the legacy city conventions. The included bank scene demonstrates the rendering subset.

## Make the world readable in use

| Subject | Design decision | Exercise |
| --- | --- | --- |
| Placement | Use one footprint, facing, plan, anchor and region from preview through construction and use. Reveal a blocked entrance by fading only the covering foreground building. | Pick a two-tile lot behind a roof. Turn, stamp, cancel, place, reopen and compare. A visible wheel, blade or clock must share its pivot in every state. |
| Residents | Keep the face understated and the silhouette compact. Describe work with one prop and a legible pose. Give the action anticipation, contact, weight and recovery. Keep the foot planted and the cargo in the cart. | Watch the same walk empty and loaded, across a bridge, at a door and at two speeds. Check that removing the destination clears hidden occupants and claims. |
| UI | Use the original borderless bitmap approach with bare icons, crop ticks, hollow circles or a transparent bar. Use restrained seasonal alert pills. Reveal the next useful action gradually. | Check English, Japanese, Korean and Simplified Chinese at 1280 × 720. Use integer bitmap scaling, including the 12 px CJK face where applicable. Check longer prices, overlap, focus and missing glyphs at night. |
| Controls | Keep quarter turns on the mouse. Preserve focus, zoom and the logical cell under inspection. Keep Q and E free of camera turns. | Rotate through four directions and return. A tree's identity, route and chosen building plan must survive. Verify that a cancelled gesture releases input. |
| Weather | Use a few staggered highlights and local impact rings. Use registered bare branches in winter and keep snow off moving water. | Trace a drop to one ring, then pause, freeze the bank, thaw, pan and resume. Check for new or stale impulses. |
| Sound | Favour soft, local feedback and nature beds. Keep the era fanfare muted. Let mute transitions continue during pause. | Check a placement, cancellation and season transition with sound enabled and muted. No music, raw audio or sound files are supplied. |

Separate pure simulation data from presentation and input. Keep authoritative grid and resident records in the simulation. Derive render state from those records. On reset, mode change, demolition or load, clear dependent visuals, mirrors and cached claims. Exercise an old save only on a disposable copy. Preserve its geography and regional choices. Keep newly added feature code in focused modules.

## One-sample review

1. **Before touching pixels**, hold the seed, view, crop, scale, lighting, weather and phase fixed. Choose the weakest read. Write a concrete prediction, such as “the entrance will stay visible when the willow moves.”
2. **First look.** Hide captions and inspect the silhouette, 1× drawing, ordinary town frame and 4× detail. Use a grayscale comparison for values. Identify the building, where to enter and where to walk first. A confused trade, repeated silhouette, missing contact, false crossing or hidden entrance needs a design change.
3. **Movement.** Test a whole cycle and the join back to frame zero. Compare contact pixels, reflected regions and cast tips. Check pause, return, direction changes and removal mid-action. Test the four real views when available. The bank script checks four projection transforms only.
4. **Technical review.** Check source registration and the changed asset family, then run the host project's actual suites after importing classes. Read the logs for missing or skipped checks, parse errors, shader errors and leaks. Report any uncovered path. A fixed-camera test cannot establish save compatibility or performance.
5. **Native review.** Inspect real 1280 × 720 frames across lighting changes. Compare the same street in a dense scene and a quiet one. If performance matters, warm up first. Measure sustained FPS, p95 frame time, stalls, draw calls and texture memory with the window focus, cap and load recorded. Repeat the starting route. Exclude capture and encoding. The legacy target is sustained 60 FPS.
6. **Decision.** Present the pair and the weakest remaining read. Fix one issue and repeat the same shot. Wait for acceptance of a new direction before scaling. An approved tree does not approve another species or a new biome.

A useful handoff identifies the source and tool versions, edited layers, pivot and region, exact command, expected result, observed differences, limits and approval scope. Use relative paths and a clean archive without editor state, private captures or account data.
