import 'package:flutter/material.dart';

/// Shared color palette used throughout the app.
///
/// Revised to a much tighter magenta/pink scheme as per the latest
/// mockups.  Only a primary magenta plus a few tints/shades are
/// needed; ancillary blue/green colors have been removed in favor of
/// lighter pink variants so the UI stays clean and professional.

// primary brand color (magenta)
const Color kPink = Color(0xFFA73F7A);
const Color kPinkDark = Color(0xFF8A3172);
const Color kPinkDeep = Color(0xFF613259);
// 25% opacity variant useful for shadows or backgrounds
const Color kPinkLight = Color(0x40A73F7A);

// light / accent tones derived from primary
const Color kBlue = Color(0xFFEFA3BC);      // renamed from blue – now a pale pink
const Color kBlueLight = Color(0xFFF8EAF0); // very soft pink
const Color kGreen = Color(0xFFFFFFFF);     // kept for compatibility (white)

// category hues (not part of the core brand palette)
const Color kCategoryMechanical = kPink;
const Color kCategoryElectronic = Color(0xFF42A5F5); // medium blue
const Color kCategorySoftware = Color(0xFF66BB6A);   // medium green

// additional app-specific categories
const Color kCategoryUrgent = Color(0xFFEF5350);    // red
const Color kCategoryWork = Color(0xFFFFB74D);      // amber/orange
const Color kCategoryPersonal = Color(0xFF90A4AE);  // blue-grey

const Color kBackgroundLight = Color(0xFFF5F0F5);
const Color kScaffoldBackground = Color(0xFFFFF5F8);