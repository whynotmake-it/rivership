---
name: coil-critique
description: Review and refine Flutter UI built with Coil. Use for a screenshot, recording, widget file, or live flow when asked for a design critique, visual polish, hierarchy, usability, or accessibility feedback.
---

# Critique a Coil interface

Review the task the person is trying to finish. A settings screen used every day should scan quickly; an irreversible decision should slow the reader down. State the task and your most important assumption. If asked only for review, don't change code.

## Look before prescribing

1. **First glance.** Where did your eye land? Compare that with the next decision. Name the visible cause: a filled action, high-contrast frame, dense paragraph or isolated gap. Preserve what already points the right way.
2. **Read the groups.** Trace the leading edges of labels, controls and descriptions. Is the gap *within* a field smaller than the gap *between* fields? Could spacing or a type role replace a border? Remove one competing emphasis before adding another. Reserve color for meaning.
3. **Try the awkward path.** What happens when there are no results, a label wraps, the save fails or someone tabs back? Check that a selected row stays identifiable when the single hover highlight moves away. Look for an error that tells the person how to recover without losing work.
4. **Separate evidence from guesses.** A screenshot shows hierarchy, not focus return, hit targets, semantics or spring behavior. Code shows intent, not the rendered result. Ask for the missing state only if it changes the recommendation. For API suggestions check the app's installed `coil` exports and examples, not just the screenshot.

## Return the few changes that matter

Lead with the largest obstacle to completing the task. For each finding give **location → observation → consequence → specific change → check**. Use the actual labels and name a Coil API only where it helps. Don't turn the review into a checklist.

> **Invite dialog, footer.** “Cancel” and “Send invite” have equally dark fills. You have to read both to find the way forward. Keep Send primary and give Cancel `CoilButtonVariant.ghost`. Compare the same dialog at phone width: the stacked order should make Send obvious without hiding Cancel.

When implementing, capture the same content and viewport before and after. Re-run the awkward path. Choose checks that could disprove the fix: Tab and Escape with focus return, touch without hover, a screen reader's name and state, 2× text in RTL, or high contrast in light and dark. Report tested outcomes separately from outstanding checks. See §§8–12 of the installed `DESIGN.md` for interaction, accessibility and writing rules.
