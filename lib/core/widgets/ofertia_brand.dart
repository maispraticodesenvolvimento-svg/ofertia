import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class OfertiaBrand extends StatelessWidget {
  const OfertiaBrand({super.key, this.fontSize = 20, this.iconSize = 32});

  final double fontSize;
  final double iconSize;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Ofertia',
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Image.asset(
            'assets/images/ofertia_mark.png',
            width: iconSize,
            height: iconSize,
            excludeFromSemantics: true,
          ),
          const SizedBox(width: 6),
          Text(
            'Ofertia',
            style: GoogleFonts.inter(
              color: Colors.white,
              fontSize: fontSize,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.5,
            ),
          ),
        ]),
      );
}
