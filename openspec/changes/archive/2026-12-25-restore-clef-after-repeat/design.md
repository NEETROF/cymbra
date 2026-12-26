## Context

The Staff view unrolls repeats: a written bar appears once per pass. Its notes took their clef from a value updated bar after bar in the played order. The Partition view, which draws each bar once, already computed the clef each written bar opens under.

## Decisions

- **Use the written order in both views.** The Partition view's calculation moves to `openingClefsOf` and the Staff view looks up the written bar of each played slot. The alternative, resetting the clef at each jump, would need the same lookup.
- **Keep the small clef derived from the notes.** The Staff view already draws a small clef where two consecutive notes have different clefs, so the return to the first clef is announced with no extra code.
