// Arabic accessibility toolbar for the mobile remote session screen.
//
// UI-only addition: every action goes through the existing InputModel
// dispatcher / session FFI, so the wire protocol is unchanged. The office
// audio URL and all Phase 2 settings are stored only in the app's local
// options on the phone; no ID, password or private URL is ever hardcoded.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../common.dart';
import '../../models/arabic_accessibility_settings.dart';
import '../../models/input_model.dart';
import '../../models/platform_model.dart';

/// Local option key for the user-saved office audio (voice room) URL.
const String kCustomOfficeAudioUrlKey = 'custom-office-audio-url';

/// Local option key for the optional auto-reconnect toggle ('Y' = on).
const String kCustomAutoReconnectKey = 'custom-auto-reconnect';

/// Collapsible, high-contrast floating toolbar with large Arabic-labelled
/// touch targets (minimum 52dp) for one-tap remote control.
class ArabicAccessibilityToolbar extends StatefulWidget {
  const ArabicAccessibilityToolbar({Key? key}) : super(key: key);

  @override
  State<ArabicAccessibilityToolbar> createState() =>
      _ArabicAccessibilityToolbarState();
}

class _ArabicAccessibilityToolbarState
    extends State<ArabicAccessibilityToolbar> {
  bool _expanded = false;
  bool _showKeys = false;
  bool _showFn = false;
  bool _dragLock = false;
  bool _middleDrag = false;
  Timer? _scrollTimer;

  // Sticky modifiers: 0 = off, 1 = latched (released after the next key),
  // 2 = locked (double-tap; stays until tapped again).
  final Map<String, int> _modifiers = {
    'ctrl': 0,
    'alt': 0,
    'shift': 0,
    'command': 0,
  };

  InputModel get _input => gFFI.inputModel;

  @override
  void dispose() {
    _scrollTimer?.cancel();
    // Never leave a button or modifier stuck on the remote PC.
    if (_dragLock) _input.sendMouse('up', MouseButtons.left);
    if (_middleDrag) _input.sendMouse('up', MouseButtons.wheel);
    _input.resetModifiers();
    super.dispose();
  }

  void _syncModifiers() {
    _input.ctrl = _modifiers['ctrl']! > 0;
    _input.alt = _modifiers['alt']! > 0;
    _input.shift = _modifiers['shift']! > 0;
    _input.command = _modifiers['command']! > 0;
  }

  void _releaseLatchedModifiers() {
    var changed = false;
    for (final key in _modifiers.keys) {
      if (_modifiers[key] == 1) {
        _modifiers[key] = 0;
        changed = true;
      }
    }
    if (changed) {
      _syncModifiers();
      if (mounted) setState(() {});
    }
  }

  void _sendKey(String name) {
    _syncModifiers();
    _input.inputKey(name);
    _releaseLatchedModifiers();
  }

  void _ctrlKey(String key) {
    final old = _input.ctrl;
    _input.ctrl = true;
    _input.inputKey(key);
    _input.ctrl = old;
    _releaseLatchedModifiers();
  }

  Future<void> _doubleClick() async {
    await _input.tap(MouseButtons.left);
    await Future<void>.delayed(const Duration(milliseconds: 90));
    await _input.tap(MouseButtons.left);
  }

  Future<void> _toggleDragLock() async {
    final next = !_dragLock;
    setState(() => _dragLock = next);
    await _input.sendMouse(next ? 'down' : 'up', MouseButtons.left);
  }

  Future<void> _toggleMiddleDrag() async {
    final next = !_middleDrag;
    setState(() => _middleDrag = next);
    await _input.sendMouse(next ? 'down' : 'up', MouseButtons.wheel);
  }

  void _startScroll(int direction) {
    _scrollTimer?.cancel();
    _input.scroll(direction);
    _scrollTimer = Timer.periodic(const Duration(milliseconds: 120), (_) {
      _input.scroll(direction);
    });
  }

  void _stopScroll() {
    _scrollTimer?.cancel();
    _scrollTimer = null;
  }

  Future<void> _openOfficeAudio() async {
    final saved = bind.mainGetLocalOption(key: kCustomOfficeAudioUrlKey);
    if (saved.isEmpty) {
      await _editOfficeAudioUrl();
      return;
    }
    final uri = Uri.tryParse(saved);
    if (uri == null || !uri.hasScheme) {
      await _editOfficeAudioUrl();
      return;
    }
    // External app/browser, so the RustDesk session stays alive.
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _editOfficeAudioUrl() async {
    final controller = TextEditingController(
        text: bind.mainGetLocalOption(key: kCustomOfficeAudioUrlKey));
    final result = await showDialog<String>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('صوت المكتب'),
          content: TextField(
            controller: controller,
            autofocus: true,
            keyboardType: TextInputType.url,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(
              labelText: 'رابط غرفة الصوت',
              hintText: 'https://…',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              onPressed: () =>
                  Navigator.of(context).pop(controller.text.trim()),
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
    if (result != null) {
      await bind.mainSetLocalOption(
          key: kCustomOfficeAudioUrlKey, value: result);
    }
  }

  Future<void> _dictate() async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('كتابة / إملاء'),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLines: 5,
            minLines: 3,
            style: const TextStyle(fontSize: 20),
            decoration: const InputDecoration(
              hintText: 'اكتب أو املِ بالميكروفون…',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(controller.text),
              child: const Text('إرسال'),
            ),
          ],
        ),
      ),
    );
    if (result != null && result.isNotEmpty) {
      // sessionInputString is RustDesk's existing Unicode text path: the
      // full Arabic string is sent as text, not as per-key events, so
      // Arabic characters are not dropped by the remote keyboard layout.
      bind.sessionInputString(sessionId: gFFI.sessionId, value: result);
    }
  }

  Widget _button(String label, VoidCallback onTap,
      {VoidCallback? onLongPress, bool active = false, Color? activeColor}) {
    return Padding(
      padding: const EdgeInsets.all(4),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 52, minHeight: 52),
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor:
                active ? (activeColor ?? Colors.orange) : Colors.white,
            foregroundColor: Colors.black,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            textStyle:
                const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: onTap,
          onLongPress: onLongPress,
          child: Text(label),
        ),
      ),
    );
  }

  /// Press-and-hold scroll button (tap = one wheel step).
  Widget _scrollButton(String label, int direction) {
    return Padding(
      padding: const EdgeInsets.all(4),
      child: Listener(
        onPointerDown: (_) => _startScroll(direction),
        onPointerUp: (_) => _stopScroll(),
        onPointerCancel: (_) => _stopScroll(),
        child: Container(
          constraints: const BoxConstraints(minWidth: 52, minHeight: 52),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(label,
              style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.black)),
        ),
      ),
    );
  }

  Widget _modifierButton(String label, String key) {
    final state = _modifiers[key]!;
    return Padding(
      padding: const EdgeInsets.all(4),
      child: GestureDetector(
        onTap: () {
          setState(() {
            // Locked -> off; otherwise latch on (tap again to cancel).
            _modifiers[key] = state == 0 ? 1 : 0;
            _syncModifiers();
          });
        },
        onDoubleTap: () {
          setState(() {
            _modifiers[key] = 2;
            _syncModifiers();
          });
        },
        child: Container(
          constraints: const BoxConstraints(minWidth: 52, minHeight: 52),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: state == 2
                ? Colors.redAccent
                : state == 1
                    ? Colors.orange
                    : Colors.white,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(label,
              style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: Colors.black)),
        ),
      ),
    );
  }

  Widget _sectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 2),
      child: Text(text,
          textAlign: TextAlign.center,
          style: const TextStyle(
              color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)),
    );
  }

  Widget _speedRow() {
    final current = ArabicAccessibilitySettings.mouseSpeed;
    return Wrap(
      alignment: WrapAlignment.center,
      children: [
        for (final step in ArabicAccessibilitySettings.speedSteps)
          _button('${step}x', () async {
            await ArabicAccessibilitySettings.setMouseSpeed(step);
            if (mounted) setState(() {});
          }, active: current == step),
        _button('تسارع الماوس', () async {
          await ArabicAccessibilitySettings.setMouseAccel(
              !ArabicAccessibilitySettings.mouseAccel);
          if (mounted) setState(() {});
        }, active: ArabicAccessibilitySettings.mouseAccel),
        _button('تتبع المؤشر', () async {
          await ArabicAccessibilitySettings.setFollowCursor(
              !ArabicAccessibilitySettings.followCursor);
          if (mounted) setState(() {});
        }, active: ArabicAccessibilitySettings.followCursor),
      ],
    );
  }

  Widget _keysBar() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            _modifierButton('Ctrl', 'ctrl'),
            _modifierButton('Alt', 'alt'),
            _modifierButton('Shift', 'shift'),
            _modifierButton('Win', 'command'),
            _button('Tab', () => _sendKey('VK_TAB')),
            _button('Esc', () => _sendKey('VK_ESCAPE')),
            _button('Del', () => _sendKey('VK_DELETE')),
            _button('⌫', () => _sendKey('VK_BACK')),
            _button('←', () => _sendKey('VK_LEFT')),
            _button('↑', () => _sendKey('VK_UP')),
            _button('↓', () => _sendKey('VK_DOWN')),
            _button('→', () => _sendKey('VK_RIGHT')),
            _button('F1-F12', () => setState(() => _showFn = !_showFn),
                active: _showFn),
          ],
        ),
        if (_showFn)
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              for (var i = 1; i <= 12; i++)
                _button('F$i', () => _sendKey('VK_F$i')),
            ],
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Material(
        color: Colors.transparent,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.88),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white, width: 1.5),
          ),
          padding: const EdgeInsets.all(6),
          child: _expanded
              ? ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 460),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          alignment: WrapAlignment.center,
                          children: [
                            _button('كليك يمين',
                                () => _input.tap(MouseButtons.right)),
                            _button('دبل كليك', _doubleClick),
                            _button('Enter', () => _sendKey('VK_ENTER')),
                            _button('Esc', () => _sendKey('VK_ESCAPE')),
                            _button('نسخ', () => _ctrlKey('VK_C')),
                            _button('لصق', () => _ctrlKey('VK_V')),
                            _button('تراجع', () => _ctrlKey('VK_Z')),
                            _button('حفظ', () => _ctrlKey('VK_S')),
                            _button('كتابة / إملاء', _dictate),
                            _button('صوت المكتب', _openOfficeAudio,
                                onLongPress: _editOfficeAudioUrl),
                          ],
                        ),
                        _sectionLabel('الماوس بإيد وحدة'),
                        Wrap(
                          alignment: WrapAlignment.center,
                          children: [
                            _button('قفل السحب', _toggleDragLock,
                                active: _dragLock,
                                activeColor: Colors.redAccent),
                            _button(
                                'زر أوسط', () => _input.tap(MouseButtons.wheel),
                                onLongPress: _toggleMiddleDrag,
                                active: _middleDrag,
                                activeColor: Colors.redAccent),
                            _scrollButton('▲', 1),
                            _scrollButton('▼', -1),
                          ],
                        ),
                        _sectionLabel('سرعة الماوس'),
                        _speedRow(),
                        _button('مفاتيح خاصة',
                            () => setState(() => _showKeys = !_showKeys),
                            active: _showKeys),
                        if (_showKeys) _keysBar(),
                        _button('طيّ الشريط',
                            () => setState(() => _expanded = false)),
                      ],
                    ),
                  ),
                )
              : _button('أدوات', () => setState(() => _expanded = true)),
        ),
      ),
    );
  }
}
