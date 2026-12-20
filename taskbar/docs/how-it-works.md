# How the expansion works

[← Taskbar](../README.md)

Each icon sits in a **fixed slot**. The chip is centered on that slot and grows symmetrically, so the icon
never jumps. A single value per chip, `expand` (0–1), drives everything:

```
chip width    = slot + expand × grow        grow = measured label width + gap + end padding
label clip    = expand × labelWidth         label opacity = 0.25 + expand × 0.9
pill tint     = expand × 10 % text colour
neighbour     ± expand × grow / 2           (left ones move left, right ones move right)
```

The **target** of each chip comes from the pointer position:

1. The distance from the pointer to every slot center is measured (fixed centers, not the moving chips).
2. Up to `1.5 × slot` the chip is fully expanded. It then fades out with a smoothstep until
   `2.9 × slot`.
3. The previous winner is **sticky**. It keeps the label until another slot is closer by more than
   `0.75 × slot`. This lets you move across a long label without flicker.
4. The chip directly under the pointer, including its expanded label area, always wins.

On every frame, `expand` moves toward the target. It moves quickly when opening (rate 0.22) and more
slowly when closing (0.12), normalised to real frame time. The animation stops once everything has
settled.

The original web implementation is `bindChipMotion()` in `js/web-apps-render.js` and `.app-chip` in
`css/site.css` of svec-elektro.cz. The ratios are kept the same: slot 2.35 rem, icon 1.85 rem,
gap 0.45 rem, radii 56/110/28 px.
