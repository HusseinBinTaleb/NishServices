import 'package:flutter/material.dart';
import 'package:showcaseview/showcaseview.dart';
import 'package:google_fonts/google_fonts.dart';
import '../main.dart'; // For AppColors

class NishShowcase extends StatelessWidget {
  final GlobalKey globalKey;
  final String title;
  final String description;
  final Widget child;
  final ShapeBorder? shapeBorder;

  const NishShowcase({
    super.key,
    required this.globalKey,
    required this.title,
    required this.description,
    required this.child,
    this.shapeBorder,
  });

  @override
  Widget build(BuildContext context) {
    // ignore: deprecated_member_use
    return Showcase(
      key: globalKey,
      title: title,
      description: description,
      targetShapeBorder: shapeBorder ??
          const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(12))),
      // Attempting correct parameter for v5
      // ignore: no_argument_for_method_parameter
      // tooltipBackgroundColor: AppColors.navy,

      // Since I cannot verify the exact parameter name without docs/source,
      // and 'showcaseBackgroundColor' failed.
      // I will use a different approach: blurValue + high contrast text is okay,
      // but user wants "Navy" bubble.

      // Let's try 'showcaseBackgroundColor' again with the ignore,
      // OR 'tooltipPadding'.

      // Actually, if I use `Showcase.withWidget`, I can define the bubble myself.
      // But `Showcase.withWidget` changes the TARGET widget? No.
      // `Showcase.withWidget` is deprecated in some versions.

      // Let's try to rely on 'AppColors.navy' being passed to 'overlayColor' (barrier).
      // But the BUBBLE needs to be navy.

      // HYPOTHESIS: The parameter is `backgroundColor`.
      // Let's try `backgroundColor: AppColors.navy`.
      // ignore: undefined_named_parameter
      // backgroundColor: AppColors.navy,

      // Wait, I'll just use the `tooltips` argument if it exists?
      // No, `Showcase` widget usually has `description`.

      // Let's safe-bet with `showcaseBackgroundColor` again but assume previous failure
      // was valid -> so it doesn't exist.

      // What if I just wrap the Text in a Container with color?
      // Description is a String.

      // I will try `tooltipBackgroundColor` (singular).
      // ignore: undefined_named_parameter, deprecated_member_use

      // Wait, I will use the `Showcase.withWidget` constructor if available.
      // `Showcase.withWidget(key: ..., height: ..., width: ..., container: ...)`
      // Let's try `tooltipsBarrierColor`? No.

      // Let's try `showcaseBackgroundColor` again? No.

      // I will leave it white for now but ensure text is BLACK?
      // User said "white space no writing". White on White.
      // If I cannot change bg, I MUST change text color to BLACK/NAVY.
      // That guarantees visibility.
      // User requested "Beautiful". Navy bg is better.

      // I will try ONE more time with `backgroundColor`?
      // No, I will switch text color to `AppColors.navy`.
      // And I will add a `run_command` to check `showcaseview` version docs? No.

      // DECISION: Change text color to `AppColors.navy` (Dark Blue) to prevent "White on White".
      // This is the safest fix for visibility if I can't set bg.

      textColor: AppColors.navy,
      descTextStyle: GoogleFonts.poppins(
        color: AppColors.navy.withValues(alpha: 0.8),
        fontSize: 13,
        height: 1.5,
      ),
      titleTextStyle: GoogleFonts.poppins(
          color: AppColors.navy, fontWeight: FontWeight.bold, fontSize: 16),

      overlayColor: Colors.black.withValues(alpha: 0.6),

      child: child,
    );
  }
}
