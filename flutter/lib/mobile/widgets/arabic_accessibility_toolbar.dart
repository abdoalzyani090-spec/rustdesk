// Arabic accessibility toolbar for the mobile remote session screen.
//
// UI-only addition: every action goes through the existing InputModel
// dispatcher / session FFI, so the wire protocol is unchanged. The office
// audio URL is stored only in the app's local options on the phone; no ID,
// password or private URL is ever hardcoded here.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../common.dart';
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

  InputModel get _input => gFFI.inputModel;

  void _ctrlKey(String key) {
    final old = _input.ctrl;
    _input.ctrl = true;
    _input.inputKey(key);
    _input.ctrl = old;
  }

  Future<void> _doubleClick() async {
    await _input.tap(MouseButtons.left);
    await Future<void>.delayed(const Duration(milliseconds: 90));
    await _input.tap(MouseButtons.left);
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
      bind.sessionInputString(sessionId: gFFI.sessionId, value: result);
    }
  }

  Widget _button(String label, VoidCallback onTap,
      {VoidCallback? onLongPress}) {
    return Padding(
      padding: const EdgeInsets.all(4),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 52, minHeight: 52),
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.white,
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
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.center,
                      children: [
                        _button(
                            'كليك يمين', () => _input.tap(MouseButtons.right)),
                        _button('دبل كليك', _doubleClick),
                        _button('Enter', () => _input.inputKey('VK_ENTER')),
                        _button('Esc', () => _input.inputKey('VK_ESCAPE')),
                        _button('نسخ', () => _ctrlKey('VK_C')),
                        _button('لصق', () => _ctrlKey('VK_V')),
                        _button('تراجع', () => _ctrlKey('VK_Z')),
                        _button('حفظ', () => _ctrlKey('VK_S')),
                        _button('كتابة / إملاء', _dictate),
                        _button('صوت المكتب', _openOfficeAudio,
                            onLongPress: _editOfficeAudioUrl),
                      ],
                    ),
                    _button(
                        'طيّ الشريط', () => setState(() => _expanded = false)),
                  ],
                )
              : _button('أدوات', () => setState(() => _expanded = true)),
        ),
      ),
    );
  }
}
