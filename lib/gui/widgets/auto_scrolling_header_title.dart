import 'dart:async';
import 'package:flutter/material.dart';

class AutoScrollingHeaderTitle extends StatefulWidget {
  final String text;
  final TextStyle style;
  final TextDirection? textDirection;

  const AutoScrollingHeaderTitle({
    Key? key,
    required this.text,
    required this.style,
    this.textDirection,
  }) : super(key: key);

  @override
  State<AutoScrollingHeaderTitle> createState() => _AutoScrollingHeaderTitleState();
}

class _AutoScrollingHeaderTitleState extends State<AutoScrollingHeaderTitle> {
  late ScrollController _scrollController;
  Timer? _timer;
  double _scrollOffset = 0.0;
  bool _shouldScroll = false;
  double _textWidth = 0.0;
  final double _gap = 50.0;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
  }

  @override
  void didUpdateWidget(AutoScrollingHeaderTitle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text || oldWidget.style != widget.style) {
      _stopTimer();
      _scrollOffset = 0.0;
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(0.0);
      }
    }
  }

  @override
  void dispose() {
    _stopTimer();
    _scrollController.dispose();
    super.dispose();
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  void _startTimer() {
    _stopTimer();
    if (!_shouldScroll) return;

    const speed = 35.0; // pixels per second
    const step = speed / 60.0; // pixels per frame

    _timer = Timer.periodic(const Duration(milliseconds: 16), (timer) {
      if (!_scrollController.hasClients) return;
      _scrollOffset += step;
      if (_scrollOffset >= _textWidth + _gap) {
        _scrollOffset = 0.0;
        _scrollController.jumpTo(0.0);
      } else {
        _scrollController.jumpTo(_scrollOffset);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final textDirection = widget.textDirection ?? Directionality.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final textPainter = TextPainter(
          text: TextSpan(text: widget.text, style: widget.style),
          textDirection: textDirection,
          maxLines: 1,
        )..layout();

        _textWidth = textPainter.width;
        final availableWidth = constraints.maxWidth;

        if (_textWidth > availableWidth) {
          _shouldScroll = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_timer == null) {
              _startTimer();
            }
          });

          return SizedBox(
            width: availableWidth,
            child: ClipRect(
              child: SingleChildScrollView(
                controller: _scrollController,
                scrollDirection: Axis.horizontal,
                physics: const NeverScrollableScrollPhysics(),
                child: Row(
                  children: [
                    Text(
                      widget.text,
                      style: widget.style,
                      textDirection: textDirection,
                      maxLines: 1,
                    ),
                    SizedBox(width: _gap),
                    Text(
                      widget.text,
                      style: widget.style,
                      textDirection: textDirection,
                      maxLines: 1,
                    ),
                  ],
                ),
              ),
            ),
          );
        } else {
          _shouldScroll = false;
          _stopTimer();
          if (_scrollController.hasClients && _scrollController.offset != 0.0) {
            _scrollController.jumpTo(0.0);
          }
          return Text(
            widget.text,
            style: widget.style,
            textDirection: textDirection,
            maxLines: 1,
          );
        }
      },
    );
  }
}
