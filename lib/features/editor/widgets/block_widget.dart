import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../models/block.dart';
import 'kanban_block.dart';
import 'table_block.dart';

class BlockWidget extends StatefulWidget {
  final Block block;
  final Function(Block) onChanged;
  final VoidCallback? onEnterPressed;
  final VoidCallback? onDeletePressed;

  const BlockWidget({
    super.key,
    required this.block,
    required this.onChanged,
    this.onEnterPressed,
    this.onDeletePressed,
  });

  @override
  State<BlockWidget> createState() => _BlockWidgetState();
}

class _BlockWidgetState extends State<BlockWidget> {
  late TextEditingController _controller;
  late FocusNode _focusNode;
  Timer? _debounce;

  bool get _isTextLike =>
      widget.block.type == BlockType.text ||
          widget.block.type == BlockType.heading1 ||
          widget.block.type == BlockType.heading2 ||
          widget.block.type == BlockType.heading3 ||
          widget.block.type == BlockType.bulletedList ||
          widget.block.type == BlockType.numberedList ||
          widget.block.type == BlockType.todo ||
          widget.block.type == BlockType.code ||
          widget.block.type == BlockType.link;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.block.content);
    _focusNode = FocusNode();

    _focusNode.addListener(() {
      if (!_focusNode.hasFocus) {
        _syncTextToParent();
      }
      setState(() {});
    });
  }

  @override
  void didUpdateWidget(covariant BlockWidget oldWidget) {
    super.didUpdateWidget(oldWidget);

    // If this is actually a different block, rebuild controller text.
    if (oldWidget.block.id != widget.block.id) {
      _debounce?.cancel();
      _controller.dispose();
      _focusNode.dispose();

      _controller = TextEditingController(text: widget.block.content);
      _focusNode = FocusNode();
      _focusNode.addListener(() {
        if (!_focusNode.hasFocus) {
          _syncTextToParent();
        }
        setState(() {});
      });
      return;
    }

    // Only sync external content into controller when NOT editing.
    if (!_focusNode.hasFocus &&
        _isTextLike &&
        widget.block.content != _controller.text) {
      _controller.value = TextEditingValue(
        text: widget.block.content,
        selection: TextSelection.collapsed(
          offset: widget.block.content.length,
        ),
      );
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _syncTextToParent() {
    if (_isTextLike && _controller.text != widget.block.content) {
      widget.onChanged(widget.block.copyWith(content: _controller.text));
    }
  }

  void _handleTextChanged(String text) {
    // Markdown shortcuts
    if (text == '# ') {
      widget.onChanged(
        widget.block.copyWith(type: BlockType.heading1, content: ''),
      );
      _controller.clear();
      return;
    } else if (text == '## ') {
      widget.onChanged(
        widget.block.copyWith(type: BlockType.heading2, content: ''),
      );
      _controller.clear();
      return;
    } else if (text == '- ') {
      widget.onChanged(
        widget.block.copyWith(type: BlockType.bulletedList, content: ''),
      );
      _controller.clear();
      return;
    } else if (text == '[] ') {
      widget.onChanged(
        widget.block.copyWith(type: BlockType.todo, content: ''),
      );
      _controller.clear();
      return;
    }

    // Debounced sync to avoid rebuild/focus issues on every character.
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      _syncTextToParent();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: _focusNode.hasFocus
            ? (isDark
            ? Colors.white.withValues(alpha: 0.05)
            : Colors.black.withValues(alpha: 0.02))
            : Colors.transparent,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            child: Icon(
              LucideIcons.gripVertical,
              size: 14,
              color: isDark
                  ? Colors.white.withValues(alpha: 0.5)
                  : Colors.black.withValues(alpha: 0.5),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              child: _buildBlockContent(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBlockContent() {
    switch (widget.block.type) {
      case BlockType.heading1:
        return _buildTextField(
          const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
        );

      case BlockType.heading2:
        return _buildTextField(
          const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        );

      case BlockType.heading3:
        return _buildTextField(
          const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        );

      case BlockType.text:
        return _buildTextField(const TextStyle(fontSize: 16));

      case BlockType.numberedList:
        final index = widget.block.metadata['listIndex'] ?? 1;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text("$index."),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildTextField(const TextStyle(fontSize: 16)),
            ),
          ],
        );

      case BlockType.todo:
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Checkbox(
              value: widget.block.metadata['checked'] ?? false,
              onChanged: (val) {
                final newMeta = Map<String, dynamic>.from(widget.block.metadata);
                newMeta['checked'] = val ?? false;
                widget.onChanged(widget.block.copyWith(metadata: newMeta));
              },
            ),
            Expanded(
              child: _buildTextField(const TextStyle(fontSize: 16)),
            ),
          ],
        );

      case BlockType.bulletedList:
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text("•"),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildTextField(const TextStyle(fontSize: 16)),
            ),
          ],
        );

      case BlockType.code:
        return Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.grey.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: _buildTextField(
            const TextStyle(fontFamily: 'monospace', fontSize: 14),
          ),
        );

      case BlockType.image:
        return _buildImageBlock();

      case BlockType.file:
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.grey.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Text("File block"),
        );

      case BlockType.link:
        return _buildTextField(
          const TextStyle(
            fontSize: 16,
            color: Colors.blue,
            decoration: TextDecoration.underline,
          ),
        );

      case BlockType.calendar:
        return _buildCalendarBlock();

      case BlockType.kanban:
        return KanbanBlock(
          block: widget.block,
          onChanged: widget.onChanged,
        );

      case BlockType.table:
        return TableBlock(
          block: widget.block,
          onChanged: widget.onChanged,
        );

      default:
        return _buildTextField(const TextStyle(fontSize: 16));
    }
  }

  Widget _buildTextField(TextStyle style) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return TextField(
      controller: _controller,
      focusNode: _focusNode,
      style: style.copyWith(
        fontFamily: 'Times New Roman',
        color: isDark ? Colors.white : Colors.black,
      ),
      decoration: const InputDecoration(
        border: InputBorder.none,
        hintText: 'Type / for commands...',
      ),
      maxLines: null,
      keyboardType: TextInputType.multiline,
      textInputAction: TextInputAction.newline,
      onChanged: _handleTextChanged,
      onSubmitted: (_) {
        _syncTextToParent();
        widget.onEnterPressed?.call();
      },
      onTapOutside: (_) {
        _focusNode.unfocus();
      },
    );
  }

  Widget _buildImageBlock() {
    final imagePath = widget.block.metadata['path'];

    return GestureDetector(
      onTap: () async {
        final picker = ImagePicker();
        final image = await picker.pickImage(source: ImageSource.gallery);

        if (image != null) {
          final newMeta = Map<String, dynamic>.from(widget.block.metadata);
          newMeta['path'] = image.path;
          widget.onChanged(widget.block.copyWith(metadata: newMeta));
        }
      },
      child: imagePath == null || imagePath.toString().isEmpty
          ? Container(
        height: 150,
        decoration: BoxDecoration(
          color: Colors.grey.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Center(child: Text("Select Image")),
      )
          : ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: kIsWeb
            ? Image.network(imagePath, fit: BoxFit.cover)
            : Image.file(File(imagePath), fit: BoxFit.cover),
      ),
    );
  }

  Widget _buildCalendarBlock() {
    final selected = widget.block.metadata['date'];

    return ElevatedButton(
      onPressed: () async {
        final date = await showDatePicker(
          context: context,
          firstDate: DateTime(2000),
          lastDate: DateTime(2100),
          initialDate: DateTime.now(),
        );

        if (date != null) {
          final newMeta = Map<String, dynamic>.from(widget.block.metadata);
          newMeta['date'] = date.toString();
          widget.onChanged(widget.block.copyWith(metadata: newMeta));
        }
      },
      child: Text(selected ?? "Pick Date"),
    );
  }
}