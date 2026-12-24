// Compact Arabic one-hand mouse panel for the mobile remote screen.
//
// UI-only: actions use the existing InputModel dispatcher, so the wire
// protocol is unchanged. The panel and its collapsed button hide while the
// native Android keyboard is visible; no custom keyboard bars are shown.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../common.dart';
import '../../models/arabic_accessibility_settings.dart';
import '../../models/input_model.dart';

/// Local option key kept for compatibility with the earlier toolbar.
const String kCustomOfficeAudioUrlKey = 'custom-office-audio-url';

/// Local option key kept for compatibility with the earlier toolbar.
const String kCustomAutoReconnectKey = 'custom-auto-reconnect';

class ArabicAccessibilityToolbar extends StatefulWidget {
  const ArabicAccessibilityToolbar({Key? key}) : super(key: key);

  @override
  State<ArabicAccessibilityToolbar> createState() =>
      _ArabicAccessibilityToolbarState();
}

class _ArabicAccessibilityToolbarState
    extends State<ArabicAccessibilityToolbar> {
  static const double _edge = 8;
  static const double _buttonSize = 40;
  static const double _panelMaxWidth = 250;
  static const double _panelHeight = 132;

  bool _expanded = false;
  bool _dragLock = false;
  bool _middleDrag = false;
  bool _onRight = true;
  Offset? _buttonOffset;
  Timer? _scrollTimer;

  InputModel get _input => gFFI.inputModel;

  @override
  void dispose() {
    _scrollTimer?.cancel();
    if (_dragLock) _input.sendMouse('up', MouseButtons.left);
    if (_middleDrag) _input.sendMouse('up', MouseButtons.wheel);
    super.dispose();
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

  Widget _compactButton(
    String label,
    VoidCallback onTap, {
    VoidCallback? onLongPress,
    bool active = false,
    int flex = 1,
  }) {
    return Expanded(
      flex: flex,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: SizedBox(
          height: 36,
          child: TextButton(
            style: TextButton.styleFrom(
              backgroundColor:
                  active ? const Color(0xFF8A6D1F) : const Color(0xFF252D3B),
              foregroundColor: Colors.white.withOpacity(0.92),
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, 36),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              textStyle:
                  const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            onPressed: onTap,
            onLongPress: onLongPress,
            child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
      ),
    );
  }

  Widget _scrollButton(String label, int direction) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Listener(
          onPointerDown: (_) => _startScroll(direction),
          onPointerUp: (_) => _stopScroll(),
          onPointerCancel: (_) => _stopScroll(),
          child: Container(
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFF252D3B),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: Colors.white.withOpacity(0.92),
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _panel(double width) {
    final speed = ArabicAccessibilitySettings.mouseSpeed;
    return Container(
      width: width,
      height: _panelHeight,
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
      decoration: BoxDecoration(
        color: const Color(0xD9141923),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          SizedBox(
            height: 36,
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'الماوس بإيد وحدة',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                SizedBox(
                  width: 36,
                  height: 36,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    onPressed: () => setState(() => _expanded = false),
                    icon: const Icon(Icons.close, size: 18),
                    color: Colors.white.withOpacity(0.9),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              _compactButton('قفل السحب', _toggleDragLock,
                  active: _dragLock, flex: 3),
              _compactButton(
                'أوسط',
                () => _input.tap(MouseButtons.wheel),
                onLongPress: _toggleMiddleDrag,
                active: _middleDrag,
                flex: 2,
              ),
              _scrollButton('▲', 1),
              _scrollButton('▼', -1),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              for (final step in const [1.0, 2.0, 3.0, 4.0])
                _compactButton('${step.toInt()}x', () async {
                  await ArabicAccessibilitySettings.setMouseSpeed(step);
                  if (mounted) setState(() {});
                }, active: speed == step),
              _compactButton('تسارع', () async {
                await ArabicAccessibilitySettings.setMouseAccel(
                    !ArabicAccessibilitySettings.mouseAccel);
                if (mounted) setState(() {});
              }, active: ArabicAccessibilitySettings.mouseAccel, flex: 2),
              _compactButton('تتبع', () async {
                await ArabicAccessibilitySettings.setFollowCursor(
                    !ArabicAccessibilitySettings.followCursor);
                if (mounted) setState(() {});
              }, active: ArabicAccessibilitySettings.followCursor, flex: 2),
            ],
          ),
        ],
      ),
    );
  }

  Widget _collapsedButton(Size bounds) {
    final maxX = math.max(_edge, bounds.width - _buttonSize - _edge);
    final maxY = math.max(_edge, bounds.height - _buttonSize - _edge);
    final offset =
        _buttonOffset ?? Offset(maxX, math.max(_edge, bounds.height * 0.62));
    final clamped = Offset(
      offset.dx.clamp(_edge, maxX).toDouble(),
      offset.dy.clamp(_edge, maxY).toDouble(),
    );

    return Positioned(
      left: clamped.dx,
      top: clamped.dy,
      child: GestureDetector(
        onTap: () => setState(() => _expanded = true),
        onPanUpdate: (details) {
          setState(() {
            _buttonOffset = Offset(
              (clamped.dx + details.delta.dx).clamp(_edge, maxX).toDouble(),
              (clamped.dy + details.delta.dy).clamp(_edge, maxY).toDouble(),
            );
          });
        },
        onPanEnd: (_) {
          final current = _buttonOffset ?? clamped;
          _onRight = current.dx + _buttonSize / 2 >= bounds.width / 2;
          setState(() {
            _buttonOffset = Offset(_onRight ? maxX : _edge, current.dy);
          });
        },
        child: Container(
          width: _buttonSize,
          height: _buttonSize,
          decoration: const BoxDecoration(
            color: Color(0xD9141923),
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.mouse,
            size: 20,
            color: Colors.white.withOpacity(0.92),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).viewInsets.bottom > 0) {
      return const SizedBox.shrink();
    }

    // No full-screen Material here: this overlay sits above the remote
    // canvas, and a screen-sized Material absorbs every touch, freezing
    // mouse/touch control. Only the button/panel themselves are
    // hit-testable; touches elsewhere fall through to the canvas.
    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final bounds = Size(constraints.maxWidth, constraints.maxHeight);
            if (!_expanded) {
              return Stack(children: [_collapsedButton(bounds)]);
            }

            final width = math.min(
                _panelMaxWidth, math.max(0.0, bounds.width - _edge * 2));
            final buttonY =
                _buttonOffset?.dy ?? math.max(_edge, bounds.height * 0.62);
            final maxTop =
                math.max(_edge, bounds.height - _panelHeight - _edge);
            final top = buttonY.clamp(_edge, maxTop).toDouble();

            return Stack(
              children: [
                Positioned(
                  left: _onRight ? null : _edge,
                  right: _onRight ? _edge : null,
                  top: top,
                  child: Material(
                    color: Colors.transparent,
                    child: _panel(width),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
