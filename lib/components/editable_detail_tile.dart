import 'package:daylist/components/app_icon.dart';
import 'package:daylist/components/glass.dart';
import 'package:daylist/utils/themes.dart';
import 'package:material_ui/material_ui.dart';

/// An account detail (label + value) that edits in place: tapping it opens a
/// text field with Save / Cancel. [onSave] returns an error message to show,
/// or null when the value was saved.
class EditableDetailTile extends StatefulWidget {
  const EditableDetailTile({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.onSave,
    this.placeholder = 'Not set',
    this.helperText,
    this.keyboardType,
    this.autofillHints,
    this.enabled = true,
  });

  final String label;
  final String? value;
  final IconData icon;
  final Future<String?> Function(String value) onSave;
  final String placeholder;

  /// Shown under the text field while editing.
  final String? helperText;
  final TextInputType? keyboardType;
  final Iterable<String>? autofillHints;
  final bool enabled;

  @override
  State<EditableDetailTile> createState() => _EditableDetailTileState();
}

class _EditableDetailTileState extends State<EditableDetailTile> {
  static const _duration = Duration(milliseconds: 280);

  final _controller = TextEditingController();
  bool _isEditing = false;
  bool _isSaving = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _startEditing() {
    _controller.text = widget.value ?? '';
    _controller.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _controller.text.length,
    );
    setState(() {
      _isEditing = true;
      _error = null;
    });
  }

  void _cancel() => setState(() {
    _isEditing = false;
    _error = null;
  });

  Future<void> _save() async {
    if (_isSaving) return;
    final value = _controller.text.trim();
    if (value == (widget.value ?? '').trim()) return _cancel();

    setState(() {
      _isSaving = true;
      _error = null;
    });
    final error = await widget.onSave(value);
    if (!mounted) return;
    setState(() {
      _isSaving = false;
      _error = error;
      if (error == null) _isEditing = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: _duration,
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: _duration,
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, -0.08),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        ),
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.topCenter,
          children: [...previous, ?current],
        ),
        child: _isEditing ? _buildEditor(context) : _buildSummary(context),
      ),
    );
  }

  Widget _buildSummary(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final value = widget.value;
    return ListTile(
      key: const ValueKey('summary'),
      contentPadding: EdgeInsets.zero,
      enabled: widget.enabled,
      onTap: _startEditing,
      leading: AppIcon(widget.icon),
      title: Text(widget.label),
      subtitle: Text(
        value == null || value.isEmpty ? widget.placeholder : value,
        style: Theme.of(context).textTheme.bodyLarge,
      ),
      // Tells people the row is editable before they tap it.
      trailing: Semantics(
        label: 'Edit ${widget.label.toLowerCase()}',
        child: GlassLens(
          style: glassCardStyleFor(context),
          child: DecoratedBox(
            decoration: BoxDecoration(
              // color: colors.secondaryContainer,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppIcon(
                    Icons.edit_outlined,
                    size: 16,
                    color: colors.onSecondaryContainer,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Edit',
                    style: Theme.of(context).textTheme.labelLarge
                        ?.copyWith(color: colors.onSecondaryContainer),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEditor(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(20),
      borderSide: BorderSide(color: color),
    );

    return Padding(
      key: const ValueKey('editor'),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _controller,
            autofocus: true,
            enabled: !_isSaving,
            keyboardType: widget.keyboardType,
            autofillHints: widget.autofillHints,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _save(),
            decoration: InputDecoration(
              labelText: widget.label,
              helperText: widget.helperText,
              helperMaxLines: 3,
              errorText: _error,
              errorMaxLines: 3,
              prefixIcon: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: AppIcon(widget.icon),
              ),
              border: border(colors.outline),
              enabledBorder: border(colors.outline),
              focusedBorder: border(colors.primary),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: _isSaving ? null : _cancel,
                child: const Text('Cancel'),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _isSaving ? null : _save,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: _isSaving
                      ? const SizedBox.square(
                          key: ValueKey('saving'),
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Save', key: ValueKey('save')),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
