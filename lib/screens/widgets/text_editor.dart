// lib/screens/widgets/text_editor.dart
import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/overlay_text_style.dart';
import '../../model/video_editor_models.dart';

enum TextEditorAction { updated, deleted, cancelled }

class TextEditorResult {
  final TextEditorAction action;
  final TextOverlayItem? item;
  TextEditorResult(this.action, this.item);
}

class TextEditor extends StatefulWidget {
  final TextOverlayItem item;

  const TextEditor({super.key, required this.item});

  static Future<TextEditorResult?> open(
    BuildContext context,
    TextOverlayItem item,
  ) async {
    return await showGeneralDialog<TextEditorResult>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.65),
      transitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (ctx, anim1, anim2) {
        return TextEditor(item: item);
      },
    );
  }

  @override
  State<TextEditor> createState() => _TextEditorState();
}

class _TextEditorState extends State<TextEditor> {
  late TextEditingController _textController;
  late FocusNode _focusNode;

  late Color _selectedTextColor;
  late Color _selectedBgColor;
  late int _selectedBgMode;
  late String _selectedFontStyle;
  late TextAlign _selectedAlignment;
  late double _selectedFontSize;

  bool _showColorPicker = false;
  bool _showFontPicker = false;

  final List<String> _fontStyles = [
    'Classic',
    'Modern',
    'Neon',
    'Strong',
    'Typewriter',
    'Serif',
    'Elegant',
    'Comic',
  ];

  final List<Color> _editorColors = [
    Colors.white,
    Colors.black,
    const Color(0xFFFFD700), // Gold
    const Color(0xFFFF2A6D), // Neon Pink
    const Color(0xFF05D9E8), // Neon Cyan
    const Color(0xFF00E676), // Neon Green
    const Color(0xFF9C27B0), // Purple
    const Color(0xFFFF3D00), // Red/Orange
    const Color(0xFF29B6F6), // Sky Blue
    const Color(0xFFE91E63), // Pink
  ];

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(text: widget.item.text);
    _focusNode = FocusNode();
    _selectedTextColor = widget.item.textColor;
    _selectedBgColor = widget.item.bgColor;
    _selectedBgMode = widget.item.bgMode;
    _selectedFontStyle = widget.item.fontStyle;
    _selectedAlignment = widget.item.alignment;
    _selectedFontSize = widget.item.fontSize;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _textController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _cycleBgMode() {
    setState(() {
      _selectedBgMode = (_selectedBgMode + 1) % 4;
      if (_selectedBgMode == 1) {
        if (_selectedBgColor == Colors.black &&
            _selectedTextColor == Colors.black) {
          _selectedBgColor = const Color(0xFFFFD700);
          _selectedTextColor = Colors.black;
        }
      }
    });
  }

  void _cycleAlignment() {
    setState(() {
      if (_selectedAlignment == TextAlign.center) {
        _selectedAlignment = TextAlign.left;
      } else if (_selectedAlignment == TextAlign.left) {
        _selectedAlignment = TextAlign.right;
      } else {
        _selectedAlignment = TextAlign.center;
      }
    });
  }

  void _saveAndClose() {
    _focusNode.unfocus();
    final textValue = _textController.text.trim();
    if (textValue.isNotEmpty) {
      final updatedItem = widget.item.copyWith(
        text: textValue,
        textColor: _selectedTextColor,
        bgColor: _selectedBgColor,
        fontSize: _selectedFontSize,
        fontStyle: _selectedFontStyle,
        alignment: _selectedAlignment,
        bgMode: _selectedBgMode,
      );
      Navigator.pop(
        context,
        TextEditorResult(TextEditorAction.updated, updatedItem),
      );
    } else {
      Navigator.pop(context, TextEditorResult(TextEditorAction.deleted, null));
    }
  }

  @override
  Widget build(BuildContext context) {
    final textStyle = OverlayTextStyle.getStyle(
      fontStyle: _selectedFontStyle,
      textColor: _selectedTextColor,
      fontSize: _selectedFontSize,
      bgMode: _selectedBgMode,
    );

    final bgDecoration = OverlayTextStyle.getBackground(
      bgMode: _selectedBgMode,
      bgColor: _selectedBgColor,
      textColor: _selectedTextColor,
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Stack(
          children: [
            // ── 1. Central Editable Text View ──
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 40),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: bgDecoration,
                  child: TextField(
                    controller: _textController,
                    focusNode: _focusNode,
                    textAlign: _selectedAlignment,
                    maxLines: null,
                    style: textStyle,
                    cursorColor: AppColors.accent,
                    decoration: const InputDecoration(
                      hintText: 'Type text...',
                      hintStyle: TextStyle(color: Colors.white38),
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
              ),
            ),

            // ── 2. Left Edge Vertical Font Size Slider ──
            Positioned(
              left: 12,
              top: 100,
              bottom: 120,
              child: Column(
                children: [
                  const Text(
                    'A',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Expanded(
                    child: RotatedBox(
                      quarterTurns: 3,
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 3,
                          thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 8,
                          ),
                          overlayShape: const RoundSliderOverlayShape(
                            overlayRadius: 14,
                          ),
                          activeTrackColor: Colors.white,
                          inactiveTrackColor: Colors.white30,
                          thumbColor: AppColors.accent,
                        ),
                        child: Slider(
                          value: _selectedFontSize,
                          min: 16,
                          max: 48,
                          onChanged: (val) {
                            setState(() => _selectedFontSize = val);
                          },
                        ),
                      ),
                    ),
                  ),
                  const Text(
                    'A',
                    style: TextStyle(color: Colors.white38, fontSize: 12),
                  ),
                ],
              ),
            ),

            // ── 3. Top Toolbar (Close & Done) ──
            Positioned(
              top: 8,
              left: 16,
              right: 16,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(
                      Icons.close_rounded,
                      color: Colors.white,
                      size: 28,
                    ),
                    onPressed: () {
                      _focusNode.unfocus();
                      Navigator.pop(
                        context,
                        TextEditorResult(
                          TextEditorAction.cancelled,
                          widget.item,
                        ),
                      );
                    },
                  ),
                  GestureDetector(
                    onTap: _saveAndClose,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.accent,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'Done',
                        style: TextStyle(
                          color: Colors.black,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // ── 4. Instagram Toolbar (Above Keyboard) ──
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.95),
                      Colors.black.withValues(alpha: 0.60),
                      Colors.transparent,
                    ],
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Expandable Color Picker Palette
                    if (_showColorPicker)
                      SizedBox(
                        height: 44,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: _editorColors.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 10),
                          itemBuilder: (_, index) {
                            final color = _editorColors[index];
                            final isSel = _selectedBgMode == 1
                                ? _selectedBgColor == color
                                : _selectedTextColor == color;
                            return GestureDetector(
                              onTap: () {
                                setState(() {
                                  if (_selectedBgMode == 1) {
                                    _selectedBgColor = color;
                                    _selectedTextColor = color == Colors.white
                                        ? Colors.black
                                        : Colors.white;
                                  } else {
                                    _selectedTextColor = color;
                                  }
                                });
                              },
                              child: Container(
                                width: 32,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: color,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: isSel
                                        ? AppColors.accent
                                        : Colors.white30,
                                    width: isSel ? 3.0 : 1.5,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),

                    // Expandable Font Style Carousel
                    if (_showFontPicker)
                      SizedBox(
                        height: 38,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: _fontStyles.length,
                          itemBuilder: (_, idx) {
                            final style = _fontStyles[idx];
                            final isSel = _selectedFontStyle == style;
                            return GestureDetector(
                              onTap: () {
                                setState(() => _selectedFontStyle = style);
                              },
                              child: Container(
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: isSel
                                      ? AppColors.accent
                                      : Colors.white12,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Text(
                                  style.toUpperCase(),
                                  style: TextStyle(
                                    color: isSel ? Colors.black : Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),

                    const SizedBox(height: 6),

                    // Main Instagram Icon Tools Row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        // Keyboard Toggle
                        IconButton(
                          icon: Icon(
                            _focusNode.hasFocus
                                ? Icons.keyboard_hide_outlined
                                : Icons.keyboard_outlined,
                            color: Colors.white,
                            size: 24,
                          ),
                          onPressed: () {
                            if (_focusNode.hasFocus) {
                              _focusNode.unfocus();
                            } else {
                              _focusNode.requestFocus();
                            }
                          },
                        ),

                        // Font Style ('Aa')
                        GestureDetector(
                          onTap: () {
                            setState(() {
                              _showFontPicker = !_showFontPicker;
                              if (_showFontPicker) _showColorPicker = false;
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: _showFontPicker
                                  ? AppColors.accent
                                  : Colors.white12,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'Aa',
                              style: TextStyle(
                                color: _showFontPicker
                                    ? Colors.black
                                    : Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                          ),
                        ),

                        // Color Wheel ('🎨')
                        IconButton(
                          icon: Icon(
                            Icons.color_lens_outlined,
                            color: _showColorPicker
                                ? AppColors.accent
                                : Colors.white,
                            size: 24,
                          ),
                          onPressed: () {
                            setState(() {
                              _showColorPicker = !_showColorPicker;
                              if (_showColorPicker) _showFontPicker = false;
                            });
                          },
                        ),

                        // Background Highlight Badge ('A★')
                        GestureDetector(
                          onTap: _cycleBgMode,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: _selectedBgMode > 0
                                  ? Colors.white
                                  : Colors.white12,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'A★',
                              style: TextStyle(
                                color: _selectedBgMode > 0
                                    ? Colors.black
                                    : Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ),

                        // Alignment Toggle
                        IconButton(
                          icon: Icon(
                            _selectedAlignment == TextAlign.center
                                ? Icons.format_align_center_rounded
                                : _selectedAlignment == TextAlign.left
                                ? Icons.format_align_left_rounded
                                : Icons.format_align_right_rounded,
                            color: Colors.white,
                            size: 24,
                          ),
                          onPressed: _cycleAlignment,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
