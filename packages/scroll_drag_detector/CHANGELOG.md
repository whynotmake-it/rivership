## 1.0.0-dev.6

 - **FIX**(scroll_drag_detector): take over from a scrollable at rest while a sibling is still scrolling (#492).
 - **FIX**(scroll_drag_detector): don't let a nested scrollable at rest override an outer one that isn't (#489).
 - **FIX**(scroll_drag_detector): let notifications on another axis reach detectors above (#490).

## 1.0.0-dev.5

> Note: This release has breaking changes.

 - **BREAKING** **FEAT**(scroll_drag_detector): bring a handed-off drag back to rest without configuration (#465).

## 1.0.0-dev.4

 - **FEAT**: Add `ExcludeScrollDrag` to opt nested draggable content (such as maps, canvases, or horizontal carousels) out of ancestor `ScrollDragDetector`s on selected axes (#384).
 - **DOCS**: Refresh README and standardize dartdocs (#370, #422).

## 1.0.0-dev.3

 - **FIX**(scroll_drag_detector): preserve handoff with custom scroll behaviors (#339).

    * test(scroll_drag_detector): reproduce wrapped behavior crashes
    
    * fix(scroll_drag_detector): preserve handoff with child behavior overrides
    
    ---------


## 1.0.0-dev.2

 - **FIX**(scroll_drag_detector): defer layout-time notifier updates (#344).

## 1.0.0-dev.1

 - **FIX**(scroll_drag_detector): reach the boundary before drag handoff (#337).


## 1.0.0-dev.0

> Note: This release has breaking changes.

 - **BREAKING** **FEAT**: replace `scrollableCanMoveBack` and
   `onlyDragWhenScrollWasAtTop` with required `up`, `down`, `left`, and `right`
   physical-direction modes.
 - **FEAT**: add `ScrollDragDetector.legacy` to map the previous configuration
   for conventional, non-reversed scrollables. Reversed scrollables use the
   corrected physical-direction behavior.
 - **FEAT**: support scroll-first boundary takeover and same-gesture reversal
   on both axes, including reversed scrollables.

## 0.1.0+2

 - **FIX**: immediately start clearing overscroll when letting go.

## 0.1.0+1

 - **FIX**: dragging up from a snap point performes one frame of scroll before transitioning to dragging.

## 0.1.0

> Note: This release has breaking changes.

 - **BREAKING** **FEAT**: callbacks now indicate if a scroll did, would have, or will occur.

    All callbacks in `ScrollDragDetector` besides down and cancel now pass an extra bool that
    
    - For drag update, whether the drag would have been a scroll gesture
    - For drag end, whether the drag will turn into a scroll gesture
    
    This allows consumers to better handle interactions between dragging and scrolling.


## 0.0.4

 - **FIX**: velocity scaling when overdragging with resistance.
 - **FIX**: secondary animation in cupertino sheet.
 - **FEAT**: sheets support snapping points now.

## 0.0.3

 - **FEAT**: add `onlyDragWhenScrollWasAtTop` parameter.

## 0.0.2+1

 - **FIX**: don't render overscroll indicators while we drag.
 - **FIX**: only pay attention to drags on the axis we care about.
 - **FIX**: only pay attention to relevant axes.

## 0.0.2

 - **FEAT**: stupid simple sheet and drag detector (#154).
