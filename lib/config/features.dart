import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Whether tutors can buy a Boost on this platform.
///
/// Apple requires in-app purchase for this, and Boost's per-km, per-day price
/// has no matching App Store products yet, so it is hidden on iOS.
bool get boostPurchaseEnabled => defaultTargetPlatform != TargetPlatform.iOS;

/// iOS sells digital features through Apple in-app purchase, as App Review
/// requires. Other platforms use Razorpay.
bool get useApplePurchases => defaultTargetPlatform == TargetPlatform.iOS;

/// Text shared to invite people to the app. The iOS version leaves out the
/// Google Play link, which App Review doesn't allow; add the App Store link
/// once the app is live there.
String get appInviteText {
  const text =
      'Check out FindMyTutor - Find the best tutors near you!';
  if (defaultTargetPlatform == TargetPlatform.iOS) return text;
  return '$text\n\nhttps://play.google.com/store/apps/details?id=com.findmytutor.app&hl=en_IN';
}

/// Where the share sheet points. iPad needs this, or sharing fails.
Rect? shareOrigin(BuildContext context) {
  final box = context.findRenderObject();
  if (box is! RenderBox || !box.hasSize) return null;
  final center = box.size.center(Offset.zero);
  return box.localToGlobal(center) & const Size(1, 1);
}
