import 'package:flutter/material.dart';

// ---------------------------------------------------------------------------
// Onboarding slide data — shared by the phone flow and the desktop wizard.
// ---------------------------------------------------------------------------

enum OnboardingSlideType {
  welcome,
  look,
  api,
  character,
  notifications,
  allSet,
}

class OnboardingSlideData {
  final OnboardingSlideType type;
  final String title;
  final String? desc;
  final IconData? icon;

  const OnboardingSlideData({
    required this.type,
    required this.title,
    this.desc,
    this.icon,
  });
}

/// Ordered setup flow.
///
/// [includeNotifications] is resolved by the caller because only platforms
/// that present an OS permission prompt need that slide.
List<OnboardingSlideData> buildOnboardingSlides({
  required bool includeNotifications,
}) => <OnboardingSlideData>[
  const OnboardingSlideData(
    type: OnboardingSlideType.welcome,
    title: 'onboarding_welcome_title',
    desc: 'onboarding_welcome_desc',
  ),
  const OnboardingSlideData(
    type: OnboardingSlideType.look,
    title: 'onboarding_look_title',
    desc: 'onboarding_look_desc',
    icon: Icons.palette_outlined,
  ),
  const OnboardingSlideData(
    type: OnboardingSlideType.api,
    title: 'onboarding_api_title',
    desc: 'onboarding_api_desc',
    icon: Icons.hub_outlined,
  ),
  const OnboardingSlideData(
    type: OnboardingSlideType.character,
    title: 'onboarding_character_title',
    desc: 'onboarding_character_desc',
    icon: Icons.person_add_alt_1_outlined,
  ),
  if (includeNotifications)
    const OnboardingSlideData(
      type: OnboardingSlideType.notifications,
      title: 'onboarding_notifications_title',
      desc: 'onboarding_notifications_slide_desc',
      icon: Icons.notifications_active_outlined,
    ),
  const OnboardingSlideData(
    type: OnboardingSlideType.allSet,
    title: 'onboarding_allset_title',
    desc: 'onboarding_allset_slide_desc',
    icon: Icons.check_circle_outline_rounded,
  ),
];
