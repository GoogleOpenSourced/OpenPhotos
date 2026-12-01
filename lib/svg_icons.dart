import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class AppSvg {
  static Widget icon(String rawSvg, {double size = 22, Color? color}) {
    return SvgPicture.string(
      rawSvg,
      width: size,
      height: size,
      colorFilter: color != null ? ColorFilter.mode(color, BlendMode.srcIn) : null,
    );
  }

  static Widget raw(String rawSvg, {double size = 24}) {
    return SvgPicture.string(
      rawSvg,
      width: size,
      height: size,
    );
  }

  static const String photos = '<svg viewBox="0 0 24 24" fill="currentColor"><path fill-rule="evenodd" clip-rule="evenodd" d="M5.5 4h13A2.5 2.5 0 0 1 21 6.5v11a2.5 2.5 0 0 1-2.5 2.5h-13A2.5 2.5 0 0 1 3 17.5v-11A2.5 2.5 0 0 1 5.5 4zM6 16.5h12l-3.2-4.3-2.3 2.9-2.8-3.7L6 16.5z"/></svg>';
  static const String photosOutline = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linejoin="round"><rect x="3" y="4" width="18" height="16" rx="2.5"/><path d="M6 16.5l3.7-4.8 2.8 3.6 2.3-2.9L18 16.5H6z" fill="currentColor" stroke="none"/></svg>';
  static const String collections = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><path d="M5 17V6M9 17V4M13 17V6M16.5 6.5l3.5 10.5M3 20h18"/></svg>';
  static const String create = '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M18.5 3.5a2.1 2.1 0 0 1 3 3L11.5 16.5l-3-3L18.5 3.5zM8 15c-2.2 0-3.5 1.5-3.5 3.2 0 .9-.7 1.3-1.5 1.3.8 1.3 2.3 2 3.8 2 2.4 0 4.2-1.7 4.2-3.8 0-1.5-1.3-2.7-3-2.7z"/></svg>';
  static const String search = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linecap="round"><circle cx="11" cy="11" r="6.5"/><path d="M16 16l4.5 4.5"/></svg>';
  static const String history = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"><path d="M3 12a9 9 0 1 0 3-6.7L3 8"/><path d="M3 3v5h5"/><path d="M12 7v5l3.5 2"/></svg>';
  static const String videos = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9"><circle cx="12" cy="12" r="9"/><path d="M10 8.5l6 3.5-6 3.5z" fill="currentColor" stroke="none"/></svg>';
  static const String screenshots = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round"><rect x="6" y="3" width="12" height="18" rx="2"/><path d="M9 9V7h2M15 15v2h-2"/></svg>';
  static const String favorites = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linejoin="round"><path d="M12 3.5l2.6 5.4 5.9.8-4.3 4.2 1 5.9L12 17l-5.2 2.8 1-5.9-4.3-4.2 5.9-.8z"/></svg>';
  static const String creations = '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M10 3c.5 3.6 3.4 6.5 7 7-3.6.5-6.5 3.4-7 7-.5-3.6-3.4-6.5-7-7 3.6-.5 6.5-3.4 7-7zm8 10c.3 1.7 1.6 3 3.3 3.3-1.7.3-3 1.6-3.3 3.3-.3-1.7-1.6-3-3.3-3.3 1.7-.3 3-1.6 3.3-3.3z"/></svg>';
  static const String recentlyAdded = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round"><circle cx="12" cy="12" r="9"/><path d="M12 7v5l3.5 2"/></svg>';
  static const String archive = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linejoin="round"><rect x="4" y="4" width="16" height="4" rx="1"/><path d="M5 8v10a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2V8M12 11v5M9.5 13.5L12 16l2.5-2.5"/></svg>';
  static const String locked = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linejoin="round"><rect x="5" y="10" width="14" height="10" rx="2"/><path d="M8 10V7a4 4 0 0 1 8 0v3"/><circle cx="12" cy="15" r="1.2" fill="currentColor"/></svg>';
  static const String trash = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"><path d="M4 7h16M9 4h6M6 7l1 13a2 2 0 0 0 2 2h6a2 2 0 0 0 2-2l1-13M10 11v6M14 11v6"/></svg>';
  static const String backupOff = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round"><path d="M4 4l16 16M7 18h10a4 4 0 0 0 .8-7.9A5.5 5.5 0 0 0 7.4 8.4"/></svg>';
  static const String download = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"><path d="M12 4v11M8 11l4 4 4-4M4 19h16"/></svg>';
  static const String reorder = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"><path d="M7 15l-3-3 3-3M4 12h7M17 9l3 3-3 3M20 12h-7"/></svg>';
  static const String layoutComfortable = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round"><rect x="4" y="4" width="16" height="16" rx="2"/><path d="M12 4v16M12 12h8"/></svg>';
  static const String layoutDay = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round"><rect x="4" y="4" width="7" height="7" rx="1.2"/><rect x="13" y="4" width="7" height="7" rx="1.2"/><rect x="4" y="13" width="7" height="7" rx="1.2"/><rect x="13" y="13" width="7" height="7" rx="1.2"/></svg>';
  static const String layoutMonth = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linejoin="round"><rect x="4" y="4" width="16" height="16" rx="1.8"/><path d="M9.3 4v16M14.7 4v16M4 9.3h16M4 14.7h16"/></svg>';
  static const String openPhotosPinwheel = '<svg viewBox="0 0 24 24"><path d="M12 12H5.5A4.5 4.5 0 0 1 10 7.5c1.1 0 2 .9 2 2V12z" fill="#EA4335"/><path d="M12 12V5.5A4.5 4.5 0 0 1 16.5 10c0 1.1-.9 2-2 2H12z" fill="#FBBC05"/><path d="M12 12h6.5A4.5 4.5 0 0 1 14 16.5c-1.1 0-2-.9-2-2V12z" fill="#4285F4"/><path d="M12 12v6.5A4.5 4.5 0 0 1 7.5 14c0-1.1.9-2 2-2H12z" fill="#34A853"/></svg>';
  static const String peopleIllustration = '<svg viewBox="0 0 64 64"><rect width="64" height="64" rx="14" fill="#FFFFFF"/><rect x="6" y="6" width="24" height="24" rx="5" fill="#E8F0FE"/><circle cx="18" cy="15" r="4.5" fill="#F9AB00"/><path d="M10 30c0-4.4 3.6-8 8-8s8 3.6 8 8" fill="#4285F4"/><rect x="34" y="6" width="24" height="24" rx="5" fill="#FCE8E6"/><circle cx="46" cy="15" r="4.5" fill="#9AA0A6"/><path d="M38 30c0-4.4 3.6-8 8-8s8 3.6 8 8" fill="#669DF6"/><rect x="6" y="34" width="24" height="24" rx="5" fill="#E6F4EA"/><circle cx="18" cy="43" r="4.5" fill="#3C4043"/><path d="M10 58c0-4.4 3.6-8 8-8s8 3.6 8 8" fill="#34A853"/><rect x="34" y="34" width="24" height="24" rx="5" fill="#FEF7E0"/><circle cx="46" cy="43" r="4.5" fill="#EA4335"/><path d="M38 58c0-4.4 3.6-8 8-8s8 3.6 8 8" fill="#FBBC04"/></svg>';
  static const String placesIllustration = '<svg viewBox="0 0 64 64"><rect width="64" height="64" rx="14" fill="#FFFFFF"/><circle cx="32" cy="34" r="19" fill="#E8F0FE"/><path d="M19 30c4-4 10-3 14 1 3 3 7 2 12-1" stroke="#D2E3FC" stroke-width="4" fill="none" stroke-linecap="round"/><path d="M22 18c0-3.3 2.7-6 6-6s6 2.7 6 6c0 4.5-6 11-6 11s-6-6.5-6-11z" fill="#EA4335"/><circle cx="28" cy="18" r="2.2" fill="#FFFFFF"/><path d="M38 25c0-2.8 2.2-5 5-5s5 2.2 5 5c0 3.8-5 9-5 9s-5-5.2-5-9z" fill="#FBBC04"/><circle cx="43" cy="25" r="1.8" fill="#FFFFFF"/><path d="M16 36c0-2.8 2.2-5 5-5s5 2.2 5 5c0 3.8-5 9-5 9s-5-5.2-5-9z" fill="#4285F4"/><circle cx="21" cy="36" r="1.8" fill="#FFFFFF"/></svg>';
}
