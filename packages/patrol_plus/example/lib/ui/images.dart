// Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md.
// package:material_ui needs Flutter 3.47+, above the supported minimum.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

abstract class PTImages {
  static final flutterconLogo = SvgPicture.asset(
    'assets/image/fluttercon_logo.svg',
    placeholderBuilder: (context) => const SizedBox(height: 26, width: 166),
  );
  static final confetti = SvgPicture.asset(
    'assets/image/confetti.svg',
    fit: BoxFit.cover,
  );
}
