# cymbra_lints

Checks that a screen uses the theme and the shared components of its app. Development only.

| Check | Command, from the app | Finds |
|---|---|---|
| `direct_styling` | `dart run custom_lint` | a colour, text style or shape outside `lib/theme`, `lib/components`, `lib/painters` |
| `component_exception_without_reason` | `dart run custom_lint` | an exception that does not say why |
| `repeated_structure` | `dart run cymbra_lints:component_check` | the same widget structure in two places, ignoring texts, sizes, styles and callbacks |

`component_check` also counts the direct stylings, so it can guard the baseline.

**Exception**, on the line above, always with its reason:

```dart
// ignore: repeated_structure, the store badge follows Apple's own rules
```

**Baseline.** `component_baseline.json`, next to the app's `pubspec.yaml`, holds what existed
before the checks. It only shrinks: `--update` lowers it, and never accepts a new finding. CI
also compares it with the target branch's (`--against <file>`).

**Limits.** `repeated_structure` compares shapes of at least six elements. It finds look-alikes,
not every duplicate, and may flag a chance resemblance: that is what the exception is for.
