# What the player must see

At normal town zoom, point to a threshold, trace the path away from it and follow the nearest bank. If a shadow, clump or icon makes that difficult, fix the large shapes before adding detail. In a small silhouette the roofline should identify a building's use. One glance at a tree should reveal how it grew. Use a still scene at 1× for individual marks and 2× for the town, then 4× to diagnose defects.

## Hard limits for this style

- A pure 2D, 2:1 floating land section on warm archival paper. Keep a single pixel pitch across ground, trees, cottages and far landmarks. Use a 32 × 16 diamond, crisp nearest sampling and integer placement. Preserve the cut face of the river through the slab.
- Use the [96-colour master palette](../assets/aseprite/palettes/afterbloom_iso_paper.gpl) for opaque colour and emission texels. Alpha is 0 or 255. Keep pure black and white out of painted art. Reserve `#C63F35` for the mayor alone. Normals, clips and snow codes are data. White in a binary mask is valid. Judge the rendered light separately from the source palette.
- Use espresso ink `#2C1D17` or `#3B2820` at occlusion, under eaves and on readable edges. Let adjoining lit planes meet without a dark fence around each tile. Give the light a warm upper-left face, a cooler return and a small high-value accent. Keep unbroken masses of midtone.
- Use native Aseprite Lua, editable layers and registered PNGs. Reject resampled paintings, artificial pixel filters, procedural world primitives, detached pixels, soft sprite edges and baked copies of live shadows. Preserve full projected silhouettes in motion.

## Street and architecture

![Two plans per region across five eras](images/five-eras.png)

Read the top two rows as New England and the bottom two as the Algarve. Compare down a column before comparing across it. The front step stays easy to find while the roof pitch, yard, wall mass and porch change. In [the roof study](images/roofline.png) use the right-hand return wing as the stronger silhouette. Changing only the wall tint fails the comparison.

| Era | First read | Marks that earn their space |
| --- | --- | --- |
| I | A timber frame, sheltered porch or terracotta roof | Recessed door, joinery, a short work yard |
| II | A broken roof and stone return | Staggered shingles, belvedere, framed shopfront |
| III | Brick, a stepped parapet or exposed lifting frame | Brass pivots, fine soot near the flue, working rail |
| IV | Folded glass and a distinct service structure | Separated mullions, copper ribs and planted beds |
| V | Inclined pale stone around a deep entrance | Sheltered gardens, matte joints, short metal glints, recessed amber openings |

[The courtyard](images/courtyard.png) sets the late-era daylight standard for this edition. Avoid continuous neon strips, office grids and glossy limestone. Use the dark return on steel and short sky reflections to distinguish metal. Cut signs into the wall plane with vertical jambs and 2:1 courses. Place a bell, axle, flue or winch where it could actually work. Reserve swept space for moving parts.

## Living edges

![Earlier shore at left and the accepted treatment at right](images/lakeshore.png)

Start with [Hidden Lake](images/hidden-lake.png) and [the isolated forms](images/landmark-trees.png). The green maple has a tilted leader above a notch, unequal shoulders and a visible fork. The narrow copper form has a short flare. Overlap attached blades at the contour and sunlit ridges. Cut a few gaps to reveal the branch. Leave the centre quiet. Reject round bundles, identical hooks, mirrored tiers, repeating stamps and indiscriminate bright specks.

Use [rest](images/rest.png), [gust](images/gust.png) and [the eight-second comparison](images/boughs.gif) to check scale. The trunk, fork, whole crown and foot stay still. A few neighbours trade by one source pixel. A second rim in motion indicates registration drift. Compare mixed stands, bare winter wood and reflections.

## Ground, water and weather

![Dusk on the original riverbank](images/dusk.png)

Compare [the same bank in rain](images/rain.png). These frames teach water and lighting. Use the later woodland and building sheets for shape.

- Separate crest, slope and foot even from a side view. Give ordinary ground low rises and hollows. Join road edges through turns, terraces, access bays and bridge aprons. A graded road can project horizontally. Check connectivity and the side silhouette before adding painted steps.
- Build irregular banks, tapered sandbars and pools of clear ground. Keep water visibly open around islands after drawing reeds and crowns. Follow dry contours with fields. Break repeating parcel lengths with hedges. Put low vegetation on dunes and reeds at wet margins.
- Reserve authored landmarks for their own rocks, vegetation and water. Check the entire boundary at each turn. Stock scatter obscuring an edge, a fall beginning in empty air or a road severing a protected basin fails review.
- Keep warm dusk beside cool roof planes and violet shade. Preserve dark joints on wet stone. Tie every ring to one impact and every reflection to a visible source. Reject an ochre wash, a constant cyan border, a shifted texture standing in for flow or bright reflections left behind by removed objects.
