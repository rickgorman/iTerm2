//
//  iTermEdgeNotePadView.h
//  iTerm2
//
//  Slide-out notepad panel anchored to the right edge of the terminal window.
//  Collapsed: a thin ~20px strip with a grip indicator.
//  Expanded: ~280px wide text editor, slides in on hover.
//  Stays expanded while the NSTextView is first responder (editing state).
//

#import <Cocoa/Cocoa.h>

NS_ASSUME_NONNULL_BEGIN

@protocol iTermEdgeNotePadViewDelegate <NSObject>
- (void)edgeNotePadTextDidChange:(NSString *)text;
@end

// State machine:
//   COLLAPSED → EXPANDED (mouseEntered strip)
//   EXPANDED → COLLAPSED (mouseExited panel, not editing)
//   EXPANDED → EDITING   (user clicks NSTextView)
//   EDITING  → COLLAPSED (click outside or Escape)
typedef NS_ENUM(NSInteger, iTermEdgeNotePadState) {
    iTermEdgeNotePadStateCollapsed,
    iTermEdgeNotePadStateExpanded,
    iTermEdgeNotePadStateEditing,
};

@interface iTermEdgeNotePadView : NSView

@property (nonatomic, weak, nullable) id<iTermEdgeNotePadViewDelegate> delegate;
@property (nonatomic, readonly) iTermEdgeNotePadState notePadState;

// Call when the active session changes to swap in the new session's text.
- (void)loadText:(nullable NSString *)text;

// Collapse immediately (no animation) — call when switching sessions.
- (void)collapseImmediately;

// Call after the parent view is resized to re-anchor the strip to the right edge.
- (void)repositionInParentBounds:(NSRect)parentBounds;

@end

NS_ASSUME_NONNULL_END
