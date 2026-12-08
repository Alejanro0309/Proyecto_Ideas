import 'dart:async';

import 'package:flutter/material.dart';

class PasswordPreview extends StatefulWidget {
  const PasswordPreview({
    super.key,
    required this.controller,
    required this.isVisible,
    required this.onToggle,
    required this.onTextChanged,
    this.onForceHide,
    this.backgroundColor = const Color(0xFFF5F5F0),
    this.borderColor = Colors.grey,
  });

  final TextEditingController controller;
  final bool isVisible;
  final VoidCallback onToggle;
  final VoidCallback? onTextChanged;
  final VoidCallback? onForceHide;
  final Color backgroundColor;
  final Color borderColor;

  @override
  State<PasswordPreview> createState() => _PasswordPreviewState();
}

class _PasswordPreviewState extends State<PasswordPreview> {
  late Timer _timer;
  bool _isVisible = false;
  bool _textListenerActive = false;

  @override
  void initState() {
    super.initState();
    _isVisible = widget.isVisible;
    _timer = Timer(const Duration(seconds: 8), _hide);
    _setupTextListener();
  }

  void _setupTextListener() {
    if (_textListenerActive) return;
    _textListenerActive = true;
    widget.controller.addListener(_resetTimer);
  }

  @override
  void didUpdateWidget(PasswordPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isVisible) {
      _timer = Timer(const Duration(seconds: 8), _hide);
    } else {
      _timer.cancel();
      _isVisible = false;
    }
  }

  void _resetTimer() {
    if (!_isVisible) return;
    _timer.cancel();
    _timer = Timer(const Duration(seconds: 8), _hide);
  }

  void _hide() {
    if (!mounted) return;
    setState(() {
      _isVisible = false;
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    _textListenerActive = false;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isVisible || widget.controller.text.isEmpty) {
      return const SizedBox.shrink();
    }

    final text = widget.controller.text;

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: EdgeInsets.only(
        left: 40,
        right: 10,
        top: 14,
        bottom: 14,
      ),
      decoration: BoxDecoration(
        color: widget.backgroundColor,
        border: Border(
          left: BorderSide(color: widget.borderColor, width: 1),
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Icon(
              widget.isVisible ? Icons.visibility_outlined : Icons.visibility_off_outlined,
              size: 18,
              color: Colors.grey[600],
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(
                    'Vista previa \u00b7 solo t\u00fas la ves',
                    style: TextStyle(
                      color: Colors.grey[600],
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                Expanded(
                  child: SelectableText(
                    text,
                    style: TextStyle(
                      color: Colors.deepPurple[800],
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'monospace',
                      letterSpacing: 0.7,
                    ),
                    enableInteractiveSelection: false,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
