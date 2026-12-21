// Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md.
import 'package:flutter_test/flutter_test.dart';
import 'package:meta/meta.dart';
import 'package:patrol_plus/src/platform/android/android_automator_config.dart';
import 'package:patrol_plus/src/platform/contracts/contracts.dart'
    show
        AndroidGetNativeViewsResponse,
        AndroidStopScreenRecordingResponse,
        AndroidTakeScreenshotResponse,
        GoogleApp,
        KeyboardBehavior;
import 'package:patrol_plus/src/platform/mobile/fold_posture.dart';
import 'package:patrol_plus/src/platform/mobile/mobile_automator.dart';
import 'package:patrol_plus/src/platform/selector.dart'
    show AndroidSelector, IOSSelector;

/// Provides functionality to interact with the OS that the app under test is
/// running on.
///
/// Communicates over http with the native automation server running on the
/// target device.
abstract interface class AndroidAutomator implements MobileAutomator {
  /// Opens a platform-specific app.
  ///
  /// On Android, opens the app specified by [androidAppId] (package name).
  ///
  /// You can pass a [GoogleApp] enum for common Android apps or a custom app ID string.
  ///
  /// Example with enums:
  /// ```dart
  /// await $.platform.openPlatformApp(
  ///   androidAppId: GoogleApp.chrome,
  /// );
  /// ```
  ///
  /// Example with custom app IDs:
  /// ```dart
  /// await $.platform.openPlatformApp(
  ///   androidAppId: 'com.mycompany.myapp',
  /// );
  /// ```
  Future<void> openPlatformApp({required Object androidAppId});

  /// Initializes the native automator.
  ///
  /// It's used to initialize `android.app.UiAutomation` before Flutter tests
  /// start running. It's idempotent.
  ///
  /// See also:
  ///  * https://github.com/flutter/flutter/issues/129231
  Future<void> initialize();

  /// Presses the back button.
  ///
  /// This method throws on iOS, because there's no back button.
  ///
  /// See also:
  ///  * <https://developer.android.com/reference/androidx/test/uiautomator/UiDevice#pressback>,
  ///    which is used on Android.
  Future<void> pressBack();

  /// Double presses the recent apps button.
  Future<void> pressDoubleRecentApps();

  /// Taps on the visible notification using [selector].
  ///
  /// If the notification is not visible immediately, this method waits for the
  /// notification to become visible for [timeout] duration. If [timeout] is not
  /// specified, it utilizes the [AndroidAutomatorConfig.findTimeout] duration
  /// from the configuration.
  ///
  /// Notification shade has to be opened first with [openNotifications].
  ///
  /// On iOS, only [IOSSelector.titleContains] is taken into account.
  ///
  /// See also:
  ///
  /// * [tapOnNotificationByIndex], which is less flexible but also less verbose
  Future<void> tapOnNotificationBySelector(
    AndroidSelector selector, {
    Duration? timeout,
  });

  /// Searches for the [index]-th visible notification and taps on it.
  ///
  /// If the notification is not visible immediately, this method waits for the
  /// notification to become visible for [timeout] duration. If [timeout] is not
  /// specified, it utilizes the [AndroidAutomatorConfig.findTimeout] duration
  /// from the configuration.
  ///
  /// Notification shade has to be opened first with [openNotifications].
  ///
  /// See also:
  ///
  ///  * [tapOnNotificationBySelector], which allows for more precise
  ///    specification of the notification to tap on
  Future<void> tapOnNotificationByIndex(int index, {Duration? timeout});

  /// Enables location.
  ///
  /// On Android, opens the location settings screen and toggles the location
  /// switch to enable location.
  /// If the location already enabled, it does nothing.
  Future<void> enableLocation();

  /// Disables location.
  ///
  /// On Android, opens the location settings screen and toggles the location
  /// switch to disable location.
  /// If the location already enabled, it does nothing.
  Future<void> disableLocation();

  /// Taps on the native view specified by [selector].
  ///
  /// It waits for the view to become visible for [timeout] duration. If
  /// [timeout] is not specified, it utilizes the
  /// [AndroidAutomatorConfig.findTimeout] duration from the configuration.
  /// If the native view is not found, an exception is thrown.
  Future<void> tap(AndroidSelector selector, {Duration? timeout});

  /// Double taps on the native view specified by [selector].
  ///
  /// It waits for the view to become visible for [timeout] duration. If
  /// [timeout] is not specified, it utilizes the
  /// [AndroidAutomatorConfig.findTimeout] duration from the configuration.
  /// If the native view is not found, an exception is thrown.
  ///
  /// The [delayBetweenTaps] parameter allows you to specify the duration
  /// between consecutive taps in milliseconds. This can be useful in scenarios
  /// where the target view requires a certain delay between taps to register
  /// the action correctly, such as in cases of UI responsiveness or animations.
  /// The default delay between taps is 300 milliseconds.
  ///
  /// Note: The [delayBetweenTaps] parameter is currently respected only
  /// for Android.
  Future<void> doubleTap(
    AndroidSelector selector, {
    Duration? timeout,
    Duration? delayBetweenTaps,
  });

  /// Taps at a given [location].
  ///
  /// [location] must be in the inclusive 0-1 range.
  Future<void> tapAt(Offset location);

  /// Enters text to the native view specified by [selector].
  ///
  /// If the text field isn't immediately visible, this method waits for the
  /// view to become visible. It prioritizes the [timeout] duration provided
  /// in the method call. If [timeout] is not specified, it utilizes the
  /// [AndroidAutomatorConfig.findTimeout] duration from the configuration.
  ///
  /// The native view specified by [selector] must be:
  ///  * EditText on Android
  ///  * TextField or SecureTextField on iOS
  ///
  /// See also:
  ///  * [enterTextByIndex], which is less flexible but also less verbose
  Future<void> enterText(
    AndroidSelector selector, {
    required String text,
    KeyboardBehavior? keyboardBehavior,
    Duration? timeout,
    Offset? tapLocation,
  });

  /// Enters text to the [index]-th visible text field.
  ///
  /// If the text field at [index] isn't visible immediately, this method waits
  /// for the view to become visible. It prioritizes the [timeout] duration
  /// provided in the method call. If [timeout] is not specified, it utilizes
  /// the [AndroidAutomatorConfig.findTimeout] duration from the configuration.
  ///
  /// Native views considered to be texts fields are:
  ///  * EditText on Android
  ///  * TextField or SecureTextField on iOS
  ///
  /// See also:
  ///  * [enterText], which allows for more precise specification of the text
  ///    field to enter text into
  Future<void> enterTextByIndex(
    String text, {
    required int index,
    KeyboardBehavior? keyboardBehavior,
    Duration? timeout,
    Offset? tapLocation,
  });

  /// Swipes from [from] to [to].
  ///
  /// [from] and [to] must be in the inclusive 0-1 range.
  ///
  /// On Android, [steps] controls speed and smoothness. One unit of [steps] is
  /// equivalent to 5 ms. If you want to slow down the swipe time, increase
  /// [steps]. If [swipe] doesn't work, try increasing [steps].
  Future<void> swipe({
    required Offset from,
    required Offset to,
    int steps = 12,
    bool enablePatrolLog = true,
  });

  /// Mimics the swipe back (left to right) gesture.
  ///
  /// [dy] determines the vertical offset of the swipe. It must be in the inclusive 0-1 range.
  ///
  /// This is equivalent to:
  /// $.native.swipe(
  ///    from: Offset(0, dy),
  ///    to: Offset(1, dy),
  ///  );
  ///
  /// Example usage:
  /// ```dart
  /// await tester.swipeBack(dy: 0.8); // Swipe back at 1/5 height of the screen
  /// await tester.swipeBack(); // Swipe back at the center of the screen
  /// ```
  Future<void> swipeBack({double dy = 0.5});

  /// Simulates pull-to-refresh gesture.
  ///
  /// It swipes from [from] to [to].
  ///
  /// [steps] controls the speed and smoothness of the swipe. More steps equals
  /// slower gesture.
  ///
  /// [from] and [to] must be in the inclusive 0-1 range.
  ///
  /// The default values simulate a typical pull-to-refresh gesture:
  /// * [from]: Center of the screen (0.5, 0.5)
  /// * [to]: Bottom center of the screen (0.5, 0.9)
  /// You can override these if scrollable content is not at the center of the
  /// screen or if the direction of the gesture is different.
  Future<void> pullToRefresh({
    Offset from = const Offset(0.5, 0.5),
    Offset to = const Offset(0.5, 0.9),
    int steps = 50,
  });

  /// Waits until the native view specified by [selector] becomes visible.
  /// It waits for the view to become visible for [timeout] duration. If
  /// [timeout] is not specified, it utilizes the
  /// [AndroidAutomatorConfig.findTimeout].
  Future<void> waitUntilVisible(AndroidSelector selector, {Duration? timeout});

  /// Taps the standard Android system dialog "Allow" button.
  ///
  /// This is useful for Android dialogs that use the platform alert button with
  /// `android:id/button1`, for example battery optimization permission dialogs.
  Future<void> allowPermission();

  /// Returns a list of native UI controls specified by [selector].
  ///
  /// If [selector] is null, returns the whole native UI tree. By default the
  /// tree skips nodes whose `isVisibleToUser` is false (and their subtrees).
  /// Pass [includeInvisibleNodes] to keep them, e.g. for WebViews that report
  /// an on-screen container as invisible. Only applies when [selector] is null.
  Future<AndroidGetNativeViewsResponse> getNativeViews(
    AndroidSelector? selector, {
    bool includeInvisibleNodes = false,
  });

  /// Captures a native screenshot ([tag] is added to the file name) for a device
  /// farm to collect. Never throws if the capture fails.
  Future<void> takeNativeScreenshot(String tag);

  /// Take and confirm the photo
  ///
  /// This method taps on the camera shutter button to take a photo, then taps
  /// on the confirmation button to accept it.
  ///
  /// You can provide custom selectors for both the shutter and confirmation buttons
  /// using [shutterButtonSelector] and [doneButtonSelector] parameters.
  /// If no custom selectors are provided, default selectors will be used.
  ///
  /// For different camera apps or device manufacturers, you may need to provide
  /// custom selectors with the appropriate resource identifiers for your specific app.
  Future<void> takeCameraPhoto({
    AndroidSelector? shutterButtonSelector,
    AndroidSelector? doneButtonSelector,
    Duration? timeout,
  });

  /// Saves a PNG screenshot of the whole device screen and returns where it was
  /// written and how large it is.
  ///
  /// [path] must be inside the app's external files directory on the device
  /// (`/storage/emulated/0/Android/data/<package>/files`), which the app can
  /// write to and `adb pull` can read without root. A relative [path] resolves
  /// against that directory; an absolute one must already point into it, and
  /// anything else — `/sdcard/shot.png`, say — is refused.
  ///
  /// Any previous file at [path] is removed first, and this throws rather than
  /// return if no PNG data was written. A stale or empty capture must never be
  /// mistakable for a fresh one.
  Future<AndroidTakeScreenshotResponse> takeScreenshot({required String path});

  /// Starts recording the device screen to an MP4 file at [path], resolved the
  /// same way as in [takeScreenshot].
  ///
  /// Returns only once the recorder is running, and throws if it never started
  /// — a recording that silently never began would otherwise be discovered
  /// only after the whole flow had run.
  ///
  /// A recording that is still running from an earlier call (for example one a
  /// failed test never stopped) is stopped and logged first, so it cannot make
  /// every later recording fail. The one this test wants is the one it starts.
  ///
  /// Without a [timeLimit] the platform default of 3 minutes applies; pass
  /// [Duration.zero] to record without a limit. [bitRate] is in bits per second.
  /// [width] and [height] are only applied together.
  ///
  /// Call [stopScreenRecording] to finish the recording. A recording still
  /// running when the test body finishes — whether it returned or threw — is
  /// stopped by `patrolTest` automatically.
  Future<void> startScreenRecording({
    required String path,
    Duration? timeLimit,
    int? bitRate,
    int? width,
    int? height,
  });

  /// Stops the recording started by [startScreenRecording] and returns where it
  /// was written, its size, and — read back from the file itself, not from a
  /// clock — its duration and frame count (the count is null on Android
  /// versions below 9, which cannot report it).
  ///
  /// Throws unless the file is something a player could open: the recorder must
  /// have exited cleanly, the MP4 must carry its `moov` index (written only
  /// during a clean shutdown; a killed recorder leaves a file of the very same
  /// size without it), and it must contain a video track with frames. Note that
  /// `screenrecord` only encodes frames when the screen changes, so a recording
  /// of a perfectly still screen fails here rather than pass off an empty file
  /// as evidence.
  Future<AndroidStopScreenRecordingResponse> stopScreenRecording();

  /// Stops a recording that [startScreenRecording] began and the test never
  /// stopped, logging that it was abandoned. Does nothing when no recording is
  /// running, and never throws — not for a native refusal, a dropped
  /// connection, or a client timeout — because it runs on cleanup paths, where
  /// an exception would mask the failure that caused them.
  ///
  /// Called by `patrolTest` after every test body; tests do not need to.
  @internal
  Future<void> stopAbandonedScreenRecording();

  /// Pick an image from the gallery
  ///
  /// This method opens the gallery and selects a single image.
  ///
  /// You can provide a custom selector for the image using [imageSelector].
  /// If no custom selector is provided, default selectors will be used.
  /// Alternatively, you can specify an [index] to select the nth image
  /// when using default selectors.
  ///
  /// Note: If you provide [imageSelector], the [index] parameter will be overwritten.
  Future<void> pickImageFromGallery({
    AndroidSelector? imageSelector,
    int? index,
    Duration? timeout,
  });

  /// Pick multiple images from the gallery
  ///
  /// This method opens the gallery and selects multiple images based on [imageIndexes].
  ///
  /// You can provide a custom selector for the images using [imageSelector].
  /// If no custom selector is provided, default selectors will be used.
  /// The method will automatically handle the selection confirmation process.
  Future<void> pickMultipleImagesFromGallery({
    required List<int> imageIndexes,
    AndroidSelector? imageSelector,
    Duration? timeout,
  });

  /// Folds a foldable device, such as a Pixel Fold, to [posture].
  ///
  /// Needs Android 12+. The posture stays until [resetFoldPosture]. An
  /// emulator's window doesn't resize, but the app does. **Experimental.**
  @experimental
  Future<void> setFoldPosture(FoldPosture posture);

  /// Gives the posture back to the hinge. **Experimental.**
  @experimental
  Future<void> resetFoldPosture();
}
