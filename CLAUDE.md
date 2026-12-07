# FF3 Ultimate: rules for Claude

## Every reply starts with the next-step block

The first thing in every reply, before anything else, is this block:

> **Next step:** <phase or task, e.g. P8 play-test fixes>
> **Model:** <Opus | Sonnet>
> **Effort:** <high | medium | low>

- At the top, never at the bottom or in the middle of the text.
- The suggestion is for the next step: Opus · high for new engine code
  (65816 routines, renderers, battle commands, event conversion), Sonnet ·
  medium for mechanical work (table diffs, porting finished tools, regression
  runs). Every new plan or phase table gets a "Model · effort" column.
- This rule applies to all of the user's projects (FF5 Ultimate has the same
  file).
