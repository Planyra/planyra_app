import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class Planyra3DButton extends StatefulWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool loading;
  final Color color;
  final IconData? icon;

  const Planyra3DButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.loading = false,
    this.color = const Color(0xFF2563EB),
    this.icon,
  });

  @override
  State<Planyra3DButton> createState() => _Planyra3DButtonState();
}

class _Planyra3DButtonState extends State<Planyra3DButton> {
  bool _pressed = false;

  bool get _disabled => widget.onPressed == null || widget.loading;

  Future<void> _tap() async {
    if (_disabled) return;

    HapticFeedback.lightImpact();
    widget.onPressed!();
  }

  @override
  Widget build(BuildContext context) {
    final shadowOpacity = _pressed ? 0.16 : 0.28;
    final offsetY = _pressed ? 2.0 : 6.0;

    return GestureDetector(
      onTapDown: _disabled ? null : (_) => setState(() => _pressed = true),
      onTapUp: _disabled
          ? null
          : (_) {
              setState(() => _pressed = false);
              _tap();
            },
      onTapCancel: _disabled ? null : () => setState(() => _pressed = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        transform: Matrix4.translationValues(0, _pressed ? 2 : 0, 0),
        height: 64,
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: _disabled
                ? [
                    Colors.grey.shade300,
                    Colors.grey.shade400,
                  ]
                : [
                    widget.color.withOpacity(0.92),
                    widget.color,
                  ],
          ),
          boxShadow: [
            BoxShadow(
              color: widget.color.withOpacity(shadowOpacity),
              blurRadius: _pressed ? 8 : 16,
              offset: Offset(0, offsetY),
            ),
          ],
        ),
        child: Center(
          child: widget.loading
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: Colors.white,
                  ),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.icon != null) ...[
                      Icon(widget.icon, color: Colors.white, size: 22),
                      const SizedBox(width: 10),
                    ],
                    Text(
                      widget.text,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}