//
//  iTermEdgeNotePadView.m
//  iTerm2
//

#import "iTermEdgeNotePadView.h"

static const CGFloat kCollapsedWidth = 20.0;
static const CGFloat kExpandedWidth = 280.0;
static const CGFloat kHeightFraction = 0.6;
static const CGFloat kCornerRadius = 6.0;
static const CGFloat kAnimationDuration = 0.18;

@interface iTermEdgeNotePadView () <NSTextViewDelegate>
@end

@implementation iTermEdgeNotePadView {
    NSVisualEffectView *_effectView;
    NSScrollView *_scrollView;
    NSTextView *_textView;

    // Strip tracking area (collapsed state — the ~20px grip)
    NSTrackingArea *_stripTrackingArea;
    // Panel tracking area (expanded state — full panel bounds)
    NSTrackingArea *_panelTrackingArea;

    iTermEdgeNotePadState _state;
    BOOL _mouseInsidePanel;
}

- (instancetype)initWithFrame:(NSRect)frameRect {
    self = [super initWithFrame:frameRect];
    if (self) {
        self.wantsLayer = YES;

        // Visual effect backing (blurred sidebar material)
        _effectView = [[NSVisualEffectView alloc] initWithFrame:self.bounds];
        _effectView.material = NSVisualEffectMaterialSidebar;
        _effectView.blendingMode = NSVisualEffectBlendingModeBehindWindow;
        _effectView.state = NSVisualEffectStateActive;
        _effectView.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
        _effectView.wantsLayer = YES;
        _effectView.layer.cornerRadius = kCornerRadius;
        _effectView.layer.maskedCorners = kCALayerMinXMinYCorner | kCALayerMinXMaxYCorner;
        _effectView.layer.masksToBounds = YES;
        [self addSubview:_effectView];

        // Shadow on expanded panel (left and bottom edges)
        self.layer.shadowColor = [[NSColor blackColor] CGColor];
        self.layer.shadowOpacity = 0.3;
        self.layer.shadowRadius = 6.0;
        self.layer.shadowOffset = CGSizeMake(-2, 0);

        // NSScrollView + NSTextView for note content
        _scrollView = [[NSScrollView alloc] initWithFrame:self.bounds];
        _scrollView.hasVerticalScroller = YES;
        _scrollView.autohidesScrollers = YES;
        _scrollView.drawsBackground = NO;
        _scrollView.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
        [_effectView addSubview:_scrollView];

        NSTextView *tv = [[NSTextView alloc] initWithFrame:_scrollView.bounds];
        tv.delegate = self;
        tv.font = [NSFont monospacedSystemFontOfSize:12.0 weight:NSFontWeightRegular];
        tv.drawsBackground = NO;
        tv.textColor = [NSColor labelColor];
        tv.richText = NO;
        tv.importsGraphics = NO;
        tv.allowsUndo = YES;
        tv.automaticSpellingCorrectionEnabled = NO;
        tv.automaticDashSubstitutionEnabled = NO;
        tv.automaticQuoteSubstitutionEnabled = NO;
        tv.automaticTextReplacementEnabled = NO;
        tv.continuousSpellCheckingEnabled = NO;
        tv.grammarCheckingEnabled = NO;
        tv.autoresizingMask = NSViewWidthSizable;
        tv.minSize = NSMakeSize(0, _scrollView.bounds.size.height);
        tv.maxSize = NSMakeSize(CGFloat_MAX, CGFloat_MAX);
        tv.verticallyResizable = YES;
        tv.horizontallyResizable = NO;
        tv.textContainer.widthTracksTextView = YES;
        _textView = tv;
        [_scrollView setDocumentView:_textView];

        _state = iTermEdgeNotePadStateCollapsed;

        // Initially: only show the strip (collapsed width). Parent positions us.
        // Shadow hidden while collapsed.
        [self updateShadowForState:_state];
    }
    return self;
}

#pragma mark - Public API

- (void)loadText:(nullable NSString *)text {
    _textView.string = text ?: @"";
}

- (iTermEdgeNotePadState)notePadState {
    return _state;
}

- (void)collapseImmediately {
    [self transitionToState:iTermEdgeNotePadStateCollapsed animated:NO];
}

- (void)repositionInParentBounds:(NSRect)parentBounds {
    self.frame = [self frameForState:_state inParentBounds:parentBounds];
}

#pragma mark - State Transitions

- (void)transitionToState:(iTermEdgeNotePadState)newState animated:(BOOL)animated {
    if (_state == newState) {
        return;
    }
    _state = newState;

    // Resign first responder when collapsing
    if (newState == iTermEdgeNotePadStateCollapsed) {
        if ([_textView.window firstResponder] == _textView) {
            [_textView.window makeFirstResponder:nil];
        }
    }

    [self updateTrackingAreas];
    [self updateShadowForState:newState];
    [self setNeedsDisplay:YES];

    NSRect parentBounds = self.superview.bounds;
    NSRect newFrame = [self frameForState:newState inParentBounds:parentBounds];

    if (animated) {
        [NSAnimationContext runAnimationGroup:^(NSAnimationContext *context) {
            context.duration = kAnimationDuration;
            context.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
            self.animator.frame = newFrame;
        } completionHandler:nil];
    } else {
        self.frame = newFrame;
    }
}

- (NSRect)frameForState:(iTermEdgeNotePadState)state inParentBounds:(NSRect)parentBounds {
    const CGFloat parentWidth = NSWidth(parentBounds);
    const CGFloat parentHeight = NSHeight(parentBounds);
    const CGFloat panelHeight = floor(parentHeight * kHeightFraction);
    const CGFloat yOrigin = floor((parentHeight - panelHeight) / 2.0);

    CGFloat panelWidth;
    switch (state) {
        case iTermEdgeNotePadStateCollapsed:
            panelWidth = kCollapsedWidth;
            break;
        case iTermEdgeNotePadStateExpanded:
        case iTermEdgeNotePadStateEditing:
            panelWidth = kExpandedWidth;
            break;
    }

    return NSMakeRect(parentWidth - panelWidth, yOrigin, panelWidth, panelHeight);
}

- (void)updateShadowForState:(iTermEdgeNotePadState)state {
    self.layer.shadowOpacity = (state == iTermEdgeNotePadStateCollapsed) ? 0.0 : 0.3;
}

#pragma mark - Tracking Areas

- (void)updateTrackingAreas {
    [super updateTrackingAreas];

    if (_stripTrackingArea) {
        [self removeTrackingArea:_stripTrackingArea];
        _stripTrackingArea = nil;
    }
    if (_panelTrackingArea) {
        [self removeTrackingArea:_panelTrackingArea];
        _panelTrackingArea = nil;
    }

    NSTrackingAreaOptions baseOptions = NSTrackingMouseEnteredAndExited | NSTrackingActiveAlways;

    if (_state == iTermEdgeNotePadStateCollapsed) {
        // Track the entire collapsed strip
        _stripTrackingArea = [[NSTrackingArea alloc] initWithRect:self.bounds
                                                          options:baseOptions
                                                            owner:self
                                                         userInfo:@{@"area": @"strip"}];
        [self addTrackingArea:_stripTrackingArea];
    } else {
        // Track full expanded panel
        _panelTrackingArea = [[NSTrackingArea alloc] initWithRect:self.bounds
                                                          options:baseOptions
                                                            owner:self
                                                         userInfo:@{@"area": @"panel"}];
        [self addTrackingArea:_panelTrackingArea];
    }
}

- (void)mouseEntered:(NSEvent *)event {
    NSDictionary *userInfo = event.trackingArea.userInfo;
    NSString *area = userInfo[@"area"];

    if ([area isEqualToString:@"strip"] && _state == iTermEdgeNotePadStateCollapsed) {
        [self transitionToState:iTermEdgeNotePadStateExpanded animated:YES];
    }
    _mouseInsidePanel = YES;
}

- (void)mouseExited:(NSEvent *)event {
    _mouseInsidePanel = NO;
    if (_state == iTermEdgeNotePadStateExpanded) {
        [self transitionToState:iTermEdgeNotePadStateCollapsed animated:YES];
    }
    // If EDITING, do not auto-collapse — user must click outside or press Escape.
}

#pragma mark - Keyboard

- (BOOL)performKeyEquivalent:(NSEvent *)event {
    // Escape collapses even in editing state
    if (event.keyCode == 53 /* Escape */ && _state == iTermEdgeNotePadStateEditing) {
        [self transitionToState:iTermEdgeNotePadStateCollapsed animated:YES];
        return YES;
    }
    return [super performKeyEquivalent:event];
}

#pragma mark - Drawing (grip indicator)

- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];

    if (_state != iTermEdgeNotePadStateCollapsed) {
        return;
    }

    // Draw 3 horizontal dots centered in the collapsed strip as a grip indicator.
    [[NSColor tertiaryLabelColor] set];
    const CGFloat dotSize = 3.0;
    const CGFloat spacing = 6.0;
    const CGFloat totalHeight = 3 * dotSize + 2 * spacing;
    const CGFloat startY = floor((NSHeight(self.bounds) - totalHeight) / 2.0);
    const CGFloat centerX = floor(NSWidth(self.bounds) / 2.0 - dotSize / 2.0);

    for (int i = 0; i < 3; i++) {
        NSRect dotRect = NSMakeRect(centerX,
                                    startY + i * (dotSize + spacing),
                                    dotSize,
                                    dotSize);
        NSBezierPath *dot = [NSBezierPath bezierPathWithOvalInRect:dotRect];
        [dot fill];
    }
}

#pragma mark - Layout

- (void)resizeWithOldSuperviewSize:(NSSize)oldSize {
    [super resizeWithOldSuperviewSize:oldSize];
    // Re-anchor to right edge when parent resizes
    if (self.superview) {
        NSRect parentBounds = self.superview.bounds;
        NSRect newFrame = [self frameForState:_state inParentBounds:parentBounds];
        self.frame = newFrame;
    }
}

#pragma mark - NSTextViewDelegate

- (void)textViewDidChangeSelection:(NSTextView *)textView {
    // When user clicks into the text view and it's not in editing state yet, enter editing.
    if (_state == iTermEdgeNotePadStateExpanded) {
        if ([textView.window firstResponder] == textView) {
            _state = iTermEdgeNotePadStateEditing;
        }
    }
}

- (void)textDidChange:(NSNotification *)notification {
    [self.delegate edgeNotePadTextDidChange:_textView.string];
}

#pragma mark - hitTest override

// Pass clicks to our subviews even in collapsed state (for text view),
// but when collapsed just the strip area (tracking already handles expand).
- (NSView *)hitTest:(NSPoint)point {
    if (_state == iTermEdgeNotePadStateCollapsed) {
        // Only respond to hits within our own frame; don't forward to text view.
        if (NSPointInRect(point, self.frame)) {
            return self;
        }
        return nil;
    }
    return [super hitTest:point];
}

@end
