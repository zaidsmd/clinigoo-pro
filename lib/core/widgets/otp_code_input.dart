import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_typography.dart';

enum OtpInputStatus { idle, error, valid }

class OtpCodeInput extends StatefulWidget {
  const OtpCodeInput({
    super.key,
    this.length = 6,
    required this.onChanged,
    this.onCompleted,
    this.status = OtpInputStatus.idle,
    this.enabled = true,
    this.autoFocus = true,
  });

  final int length;
  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onCompleted;
  final OtpInputStatus status;
  final bool enabled;
  final bool autoFocus;

  @override
  State<OtpCodeInput> createState() => _OtpCodeInputState();
}

class _OtpCodeInputState extends State<OtpCodeInput>
    with TickerProviderStateMixin {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;
  late final AnimationController _shakeController;
  late final AnimationController _validController;
  late final AnimationController _cursorController;

  String _code = '';

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
    _focusNode = FocusNode()..addListener(() => setState(() {}));

    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _validController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
    _cursorController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
    )..repeat(reverse: true);

    if (widget.autoFocus && widget.enabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _focusNode.requestFocus();
        }
      });
    }
  }

  @override
  void didUpdateWidget(covariant OtpCodeInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.status == OtpInputStatus.error &&
        oldWidget.status != OtpInputStatus.error) {
      HapticFeedback.mediumImpact();
      _shakeController.forward(from: 0);
    } else if (widget.status == OtpInputStatus.valid &&
        oldWidget.status != OtpInputStatus.valid) {
      HapticFeedback.lightImpact();
      _validController.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    _shakeController.dispose();
    _validController.dispose();
    _cursorController.dispose();
    super.dispose();
  }

  void _onTextChanged(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'\D'), '');
    final next = cleaned.length > widget.length
        ? cleaned.substring(0, widget.length)
        : cleaned;

    if (next != _controller.text) {
      _controller.value = TextEditingValue(
        text: next,
        selection: TextSelection.collapsed(offset: next.length),
      );
    }

    if (next.length > _code.length) {
      HapticFeedback.selectionClick();
    }

    setState(() => _code = next);
    widget.onChanged(next);

    if (next.length == widget.length) {
      widget.onCompleted?.call(next);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasFocus = _focusNode.hasFocus;
    final activeIndex =
        _code.length < widget.length ? _code.length : widget.length - 1;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (widget.enabled) {
          _focusNode.requestFocus();
          SystemChannels.textInput.invokeMethod('TextInput.show');
        }
      },
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Hidden single TextField for silky typing, backspace, autofill & paste
          SizedBox(
            width: 1,
            height: 1,
            child: Opacity(
              opacity: 0,
              child: TextField(
                controller: _controller,
                focusNode: _focusNode,
                enabled: widget.enabled,
                autofocus: widget.autoFocus,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.oneTimeCode],
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(widget.length),
                ],
                onChanged: _onTextChanged,
              ),
            ),
          ),

          // Visual 3 • 3 animated OTP cells
          AnimatedBuilder(
            animation: Listenable.merge([_shakeController, _validController]),
            builder: (context, child) {
              final s = _shakeController.value;
              final dx = _shakeController.isAnimating
                  ? math.sin(s * math.pi * 6) * (1 - s) * 10
                  : 0.0;
              final v = _validController.value;
              final scale = _validController.isAnimating
                  ? 1.0 + math.sin(v * math.pi) * 0.045
                  : 1.0;

              return Transform.translate(
                offset: Offset(dx, 0),
                child: Transform.scale(scale: scale, child: child),
              );
            },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: _buildCellsWithDivider(hasFocus, activeIndex),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildCellsWithDivider(bool hasFocus, int activeIndex) {
    final widgets = <Widget>[];
    final splitAt = widget.length == 6 ? 3 : -1;

    for (int i = 0; i < widget.length; i++) {
      if (i == splitAt) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Container(
              width: 8,
              height: 3,
              decoration: BoxDecoration(
                color: widget.status == OtpInputStatus.valid
                    ? AppColors.success
                    : widget.status == OtpInputStatus.error
                        ? AppColors.error.withValues(alpha: 0.5)
                        : const Color(0xFFCBD5E1),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        );
      }

      final char = i < _code.length ? _code[i] : '';
      final isFilled = char.isNotEmpty;
      final isActive = hasFocus &&
          widget.enabled &&
          (i == activeIndex && (_code.length < widget.length || i == widget.length - 1));

      Color bgColor = const Color(0xFFF1F5F9);
      Color borderColor = Colors.transparent;
      Color textColor = AppColors.textPrimary;
      List<BoxShadow> shadows = const [];

      if (widget.status == OtpInputStatus.error) {
        bgColor = AppColors.errorContainer.withValues(alpha: 0.55);
        borderColor = AppColors.error;
        textColor = AppColors.errorDark;
      } else if (widget.status == OtpInputStatus.valid) {
        bgColor = AppColors.successContainer.withValues(alpha: 0.7);
        borderColor = AppColors.success;
        textColor = AppColors.success;
        shadows = [
          BoxShadow(
            color: AppColors.success.withValues(alpha: 0.16),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ];
      } else if (isActive) {
        bgColor = Colors.white;
        borderColor = AppColors.primary;
        shadows = [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.18),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ];
      } else if (isFilled) {
        bgColor = Colors.white;
        borderColor = const Color(0xFFCBD5E1);
        shadows = const [
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ];
      }

      widgets.add(
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3.5),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              height: 60,
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: borderColor,
                  width: isActive || widget.status != OtpInputStatus.idle
                      ? 2
                      : 1.2,
                ),
                boxShadow: shadows,
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    switchInCurve: Curves.easeOutBack,
                    switchOutCurve: Curves.easeIn,
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: ScaleTransition(
                        scale: Tween<double>(begin: 0.7, end: 1.0)
                            .animate(animation),
                        child: child,
                      ),
                    ),
                    child: isFilled
                        ? Text(
                            char,
                            key: ValueKey('digit-$i-$char'),
                            style: AppTextStyles.h2.copyWith(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              color: textColor,
                            ),
                          )
                        : (isActive
                            ? FadeTransition(
                                key: ValueKey('cursor-$i'),
                                opacity: _cursorController,
                                child: Container(
                                  width: 2.2,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    color: AppColors.primary,
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              )
                            : Container(
                                key: ValueKey('dot-$i'),
                                width: 6,
                                height: 6,
                                decoration: const BoxDecoration(
                                  color: Color(0xFFCBD5E1),
                                  shape: BoxShape.circle,
                                ),
                              )),
                  ),
                  // Subtle active bottom indicator pill
                  if (isActive && widget.status == OtpInputStatus.idle)
                    Positioned(
                      bottom: 6,
                      child: Container(
                        width: 16,
                        height: 3,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return widgets;
  }
}
