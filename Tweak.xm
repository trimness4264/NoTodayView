#import <Foundation/Foundation.h>
#import <mach-o/dyld.h>
#import <objc/runtime.h>

@interface SBRootFolderView : NSObject
- (NSArray *)leadingCustomViewControllers;
- (BOOL)isLeadingCustomViewPageHiddenAtIndex:(NSUInteger)index;
- (void)setLeadingCustomViewPageHidden:(BOOL)hidden atIndex:(NSUInteger)index;
@end

@interface SBHomeScreenOverlayController : NSObject
- (double)presentationProgressForTranslation:(double)translation
    initialPresentationProgress:(double)initialProgress
    fromLeading:(BOOL)fromLeading;
- (double)finalPresentationProgressForTranslation:(double)translation
    velocity:(double)velocity
    initialPresentationProgress:(double)initialProgress
    fromLeading:(BOOL)fromLeading;
@end

static void hideTodayViewInRootFolderView(SBRootFolderView *view)
{
    NSArray *controllers = [view leadingCustomViewControllers];
    for (NSUInteger index = 0; index < controllers.count; index++) {
        id controller = controllers[index];
        if (![NSStringFromClass([controller class]) isEqualToString:@"SBTodayViewController"]) {
            continue;
        }

        if (![view isLeadingCustomViewPageHiddenAtIndex:index]) {
            [view setLeadingCustomViewPageHidden:YES atIndex:index];
        }
    }
}

%group LockScreenTodayPolicy

%hook SBMainDisplayPolicyAggregator

- (BOOL)_allowsCapabilityLockScreenTodayViewWithExplanation:(id *)explanation
{
    if (explanation != NULL) {
        *explanation = nil;
    }
    return NO;
}

%end

%end


%group HomeScreenTodayPolicy

%hook SBRootFolderController

- (BOOL)isTodayViewPageHidden
{
    return YES;
}

%end

%end


%group HomeScreenTodayIndexedPage

%hook SBRootFolderView

- (void)didMoveToWindow
{
    %orig;
    hideTodayViewInRootFolderView(self);
}

- (void)layoutSubviews
{
    %orig;
    hideTodayViewInRootFolderView(self);
}

%end

%end


%group HomeScreenTodaySidebarOverlay

%hook SBHomeScreenOverlayController

- (double)presentationProgressForTranslation:(double)translation
    initialPresentationProgress:(double)initialProgress
    fromLeading:(BOOL)fromLeading
{
    if (fromLeading) {
        return 0.0;
    }
    return %orig;
}

- (double)finalPresentationProgressForTranslation:(double)translation
    velocity:(double)velocity
    initialPresentationProgress:(double)initialProgress
    fromLeading:(BOOL)fromLeading
{
    if (fromLeading) {
        return 0.0;
    }
    return %orig;
}

%end

%end


static BOOL didInitializeHomeScreenPolicyHook = NO;
static BOOL didInitializeIndexedPageHook = NO;
static BOOL didInitializeSidebarOverlayHook = NO;

static void initializeHomeScreenHookIfAvailable(void)
{
    Class rootFolderControllerClass = objc_getClass("SBRootFolderController");
    if (!didInitializeHomeScreenPolicyHook
            && rootFolderControllerClass != Nil
            && class_getInstanceMethod(rootFolderControllerClass,
                sel_registerName("isTodayViewPageHidden")) != NULL) {
        didInitializeHomeScreenPolicyHook = YES;
        %init(HomeScreenTodayPolicy);
    }

    Class rootFolderViewClass = objc_getClass("SBRootFolderView");
    if (!didInitializeIndexedPageHook
            && rootFolderViewClass != Nil
            && class_getInstanceMethod(rootFolderViewClass,
                sel_registerName("leadingCustomViewControllers")) != NULL
            && class_getInstanceMethod(rootFolderViewClass,
                sel_registerName("isLeadingCustomViewPageHiddenAtIndex:")) != NULL
            && class_getInstanceMethod(rootFolderViewClass,
                sel_registerName("setLeadingCustomViewPageHidden:atIndex:")) != NULL) {
        didInitializeIndexedPageHook = YES;
        %init(HomeScreenTodayIndexedPage);
    }

    Class overlayControllerClass = objc_getClass("SBHomeScreenOverlayController");
    if (!didInitializeSidebarOverlayHook
            && overlayControllerClass != Nil
            && class_getInstanceMethod(overlayControllerClass,
                sel_registerName("presentationProgressForTranslation:initialPresentationProgress:fromLeading:")) != NULL
            && class_getInstanceMethod(overlayControllerClass,
                sel_registerName("finalPresentationProgressForTranslation:velocity:initialPresentationProgress:fromLeading:")) != NULL) {
        didInitializeSidebarOverlayHook = YES;
        %init(HomeScreenTodaySidebarOverlay);
    }
}

static void imageDidLoad(const struct mach_header *header, intptr_t slide)
{
    (void)header;
    (void)slide;
    initializeHomeScreenHookIfAvailable();
}


%ctor
{
    Class policyClass = objc_getClass("SBMainDisplayPolicyAggregator");
    if (policyClass != Nil && class_getInstanceMethod(policyClass,
            sel_registerName("_allowsCapabilityLockScreenTodayViewWithExplanation:")) != NULL) {
        %init(LockScreenTodayPolicy);
    }

    // This callback is immediately invoked for existing images and again for
    // future images, including a lazily loaded SpringBoardHome framework.
    _dyld_register_func_for_add_image(imageDidLoad);
}
