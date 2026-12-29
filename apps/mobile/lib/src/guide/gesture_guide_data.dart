import 'package:flutter/foundation.dart';

/// Identifiers for every gesture taught in the guide and verified in Practice mode.
enum GestureGuideId {
  cursorMove,
  scroll,
  click,
  drag,
  doublePinch,
  closeFist,
  openPalmPause,
  ytVolume,
  ytSeek,
  ytFullscreen,
}

/// One Hinglish gesture guide card describing how to perform a gesture.
@immutable
class GestureGuideItem {
  const GestureGuideItem({
    required this.id,
    required this.title,
    required this.shortGesture,
    required this.hinglishTip,
    required this.assetPath,
    required this.youtubeOnly,
  });

  final GestureGuideId id;
  final String title;
  final String shortGesture;
  final String hinglishTip;
  final String assetPath;
  final bool youtubeOnly;
}

/// Complete ordered catalog of all 10 SuperHands gestures in easy Hinglish.
const List<GestureGuideItem> kGestureGuideItems = <GestureGuideItem>[
  GestureGuideItem(
    id: GestureGuideId.cursorMove,
    title: 'Cursor move karo',
    shortGesture: '1 ungli (thumb chhod ke)',
    hinglishTip:
        'Index, middle, ring ya pinky — koi bhi ek ungli uthao aur hawa mein move karo. '
        'Mouse bilkul laptop trackpad jaisa chalega.',
    assetPath: 'assets/images/gestures/cursor_move.png',
    youtubeOnly: false,
  ),
  GestureGuideItem(
    id: GestureGuideId.scroll,
    title: 'Page scroll karo',
    shortGesture: '2 ungliyan hilao',
    hinglishTip:
        'Do ungliyan seedhi rakho aur upar-niche ya left-right move karo. '
        'Web page aur folders smoothly scroll honge.',
    assetPath: 'assets/images/gestures/scroll.png',
    youtubeOnly: false,
  ),
  GestureGuideItem(
    id: GestureGuideId.click,
    title: 'Click (select)',
    shortGesture: '1 baar pinch',
    hinglishTip:
        'Angutha aur index ungli ko halka sa ek baar touch karke chhod do. '
        'Pinch banate waqt cursor freeze ho jata hai taaki click sahi jagah lage.',
    assetPath: 'assets/images/gestures/click.png',
    youtubeOnly: false,
  ),
  GestureGuideItem(
    id: GestureGuideId.drag,
    title: 'Drag & Drop',
    shortGesture: 'Pinch karke 0.4s hold',
    hinglishTip:
        'Pinch ko thoda hold rakho aur phir haath hilao. '
        'Window ya file drag hogi — ungli chhodte hi drop ho jayega.',
    assetPath: 'assets/images/gestures/drag.png',
    youtubeOnly: false,
  ),
  GestureGuideItem(
    id: GestureGuideId.doublePinch,
    title: 'Play / Pause',
    shortGesture: '2 baar fast pinch',
    hinglishTip:
        'Jaldi-jaldi 2 baar pinch karo (300 ms ke andar). '
        'Gaana ya video turant play/pause ho jayega.',
    assetPath: 'assets/images/gestures/double_pinch.png',
    youtubeOnly: false,
  ),
  GestureGuideItem(
    id: GestureGuideId.closeFist,
    title: 'Tab ya app band karo',
    shortGesture: 'Mutthi (fist) 1 sec hold',
    hinglishTip:
        'Poori mutthi band karke 1 second rakho jab tak ring bhar na jaye. '
        'Browser mein sirf tab band hoga (Ctrl+W); baaki apps mein Alt+F4. Desktop pe kuch nahi hota.',
    assetPath: 'assets/images/gestures/close_fist.png',
    youtubeOnly: false,
  ),
  GestureGuideItem(
    id: GestureGuideId.openPalmPause,
    title: 'Pause / Resume',
    shortGesture: 'Khula haath 2 sec hold',
    hinglishTip:
        'Paanchon ungliyan khol ke 2 second dikhao — control pause ya wapas start ho jayega. '
        'PC pe Ctrl+Alt+S dabane se bhi turant ruk jata hai.',
    assetPath: 'assets/images/gestures/open_palm_pause.png',
    youtubeOnly: false,
  ),
  GestureGuideItem(
    id: GestureGuideId.ytVolume,
    title: 'YouTube volume',
    shortGesture: '3 ungliyan upar / niche',
    hinglishTip:
        'Sirf YouTube mode mein: 3 ungliyan upar le jao to volume badhega, '
        'niche laao to volume kam hoga.',
    assetPath: 'assets/images/gestures/yt_volume.png',
    youtubeOnly: true,
  ),
  GestureGuideItem(
    id: GestureGuideId.ytSeek,
    title: 'YouTube ±10 sec seek',
    shortGesture: '3 ungliyan right / left',
    hinglishTip:
        'Sirf YouTube mode mein: 3 ungliyan right swipe karo = 10 sec aage (L), '
        'left swipe karo = 10 sec peeche (J). Search box mein typing ke time ye keys safe rehti hain.',
    assetPath: 'assets/images/gestures/yt_seek.png',
    youtubeOnly: true,
  ),
  GestureGuideItem(
    id: GestureGuideId.ytFullscreen,
    title: 'YouTube fullscreen',
    shortGesture: 'Thumbs up 1 sec hold',
    hinglishTip:
        'Sirf YouTube mode mein: angutha upar karke 1 second rakho. '
        'Ring poora hone par video fullscreen ya normal ho jayega (F).',
    assetPath: 'assets/images/gestures/yt_fullscreen.png',
    youtubeOnly: true,
  ),
];
