import 'package:daylist/utils/themes.dart';
import 'package:daylist/components/multi_date_picker.dart';
import 'package:daylist/components/profile_avatar.dart';
import 'package:daylist/services/blend_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:daylist/components/app_icon.dart';

class BlendInvitationDraft {
  const BlendInvitationDraft({
    required this.username,
    required this.selectedDates,
    required this.description,
  });

  final String username;
  final List<DateTime> selectedDates;
  final String? description;
}

class CreateBlendDialog extends StatefulWidget {
  const CreateBlendDialog({super.key, this.usernameSearch});

  /// Returns usernames similar to the query; null disables suggestions.
  final Future<List<UsernameSuggestion>> Function(String query)? usernameSearch;

  @override
  State<CreateBlendDialog> createState() => _CreateBlendDialogState();
}

class _CreateBlendDialogState extends State<CreateBlendDialog> {
  final _usernameController = TextEditingController();
  final _usernameFocus = FocusNode();
  final _descriptionController = TextEditingController();
  final Set<DateTime> _selectedDates = {};
  String? _usernameError;
  String? _datesError;

  // shortcut: queries on every keystroke, add a debounce if traffic matters.
  Future<List<UsernameSuggestion>> _usernameOptions(
    TextEditingValue value,
  ) async {
    final search = widget.usernameSearch;
    if (search == null || value.text.trim().length < 2) return const [];
    try {
      return await search(value.text);
    } catch (error) {
      debugPrint('Username search failed: $error');
      return const [];
    }
  }

  Widget _buildUsernameOptions(
    BuildContext context,
    AutocompleteOnSelected<UsernameSuggestion> onSelected,
    Iterable<UsernameSuggestion> options,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    // Drops down with a fade + slight slide each time the list opens.
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, -8 * (1 - t)),
          child: child,
        ),
      ),
      child: Align(
        alignment: Alignment.topLeft,
        child: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Material(
            color: colorScheme.surfaceContainerHigh,
            elevation: 4,
            borderRadius: BorderRadius.circular(18),
            clipBehavior: Clip.antiAlias,
            // Grows/shrinks smoothly as the number of matches changes.
            child: AnimatedSize(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxHeight: 240,
                  maxWidth: 472,
                ),
                child: ListView(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  children: [
                    for (final option in options)
                      ListTile(
                        leading: ProfileAvatar(
                          username: option.username,
                          avatar: option.avatar,
                          radius: 18,
                        ),
                        title: Text(
                          option.username,
                          style: TextStyle(color: colorScheme.onSurface),
                        ),
                        onTap: () => onSelected(option),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _usernameFocus.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _submit() {
    final username = _usernameController.text.trim();
    if (username.isEmpty || _selectedDates.isEmpty) {
      setState(() {
        _usernameError = username.isEmpty ? 'Enter a username.' : null;
        _datesError = _selectedDates.isEmpty
            ? 'Select at least one date.'
            : null;
      });
      return;
    }

    Navigator.of(context).pop(
      BlendInvitationDraft(
        username: username,
        selectedDates: _selectedDates.toList()..sort(),
        description: _descriptionController.text.trim().isEmpty
            ? null
            : _descriptionController.text.trim(),
      ),
    );
  }

  Future<void> _pickDates() async {
    final today = _today;
    final dates = await showMultiDatePicker(
      context,
      initialDates: _selectedDates,
      firstDate: today,
      lastDate: today.add(const Duration(days: 90)),
      maxDates: 7,
    );
    if (dates == null || !mounted) return;

    setState(() {
      _selectedDates
        ..clear()
        ..addAll(dates);
      if (dates.isNotEmpty) _datesError = null;
    });
  }

  String _formatDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${date.day} ${months[date.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final viewInsets = MediaQuery.viewInsetsOf(context);
    final screenHeight = MediaQuery.sizeOf(context).height;

    return Padding(
      padding: EdgeInsets.only(bottom: viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: screenHeight * 0.9,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Create new blend',
                style: TextStyle(
                  color: colorScheme.onSurface,
                  fontSize: AppFontSize.subheadline,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Username',
                style: TextStyle(
                  color: colorScheme.onSurface,
                  fontSize: AppFontSize.body,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              RawAutocomplete<UsernameSuggestion>(
                textEditingController: _usernameController,
                focusNode: _usernameFocus,
                optionsBuilder: _usernameOptions,
                displayStringForOption: (option) => option.username,
                optionsViewBuilder: _buildUsernameOptions,
                onSelected: (_) => setState(() => _usernameError = null),
                fieldViewBuilder: (context, controller, focusNode, _) =>
                    TextField(
                      controller: controller,
                      focusNode: focusNode,
                      textInputAction: TextInputAction.next,
                      style: TextStyle(
                        color: colorScheme.onSurface,
                        fontSize: AppFontSize.body,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Enter their username',
                        hintStyle: TextStyle(
                          color: colorScheme.onSurfaceVariant,
                          fontSize: AppFontSize.body,
                        ),
                        errorText: _usernameError,
                        errorStyle: TextStyle(
                          color: colorScheme.error,
                          fontSize: AppFontSize.body,
                          fontWeight: FontWeight.w600,
                          height: 1.2,
                        ),
                        filled: true,
                        fillColor: colorScheme.surface,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 16,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(18),
                          borderSide: BorderSide(color: colorScheme.outline),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(18),
                          borderSide: BorderSide(color: colorScheme.outline),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(18),
                          borderSide: BorderSide(
                            color: colorScheme.primary,
                            width: 1.5,
                          ),
                        ),
                      ),
                      onChanged: (_) {
                        if (_usernameError != null) {
                          setState(() => _usernameError = null);
                        }
                      },
                    ),
              ),
              const SizedBox(height: 18),
              Container(
                decoration: BoxDecoration(
                  border: Border.all(color: colorScheme.outlineVariant),
                  borderRadius: BorderRadius.circular(18),
                ),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Blend dates',
                                style: TextStyle(
                                  color: colorScheme.onSurface,
                                  fontSize: AppFontSize.body,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Choose up to 7 days to compare',
                                style: TextStyle(
                                  color: colorScheme.onSurfaceVariant,
                                  fontSize: AppFontSize.small,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton.icon(
                          onPressed: _pickDates,
                          icon: const AppIcon(
                            Icons.calendar_month_outlined,
                            size: 21,
                          ),
                          label: const Text(
                            'Choose dates',
                            style: TextStyle(
                              fontSize: AppFontSize.body,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          style: TextButton.styleFrom(
                            foregroundColor: colorScheme.primary,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_selectedDates.isEmpty)
                      Padding(
                        padding: EdgeInsets.only(top: 12),
                        child: Text(
                          'No dates selected yet',
                          style: TextStyle(
                            color: colorScheme.onSurfaceVariant,
                            fontSize: AppFontSize.body,
                          ),
                        ),
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final date
                                in (_selectedDates.toList()..sort()))
                              Chip(
                                label: Text(_formatDate(date)),
                                labelStyle: TextStyle(
                                  color: colorScheme.onSurface,
                                  fontSize: AppFontSize.body,
                                ),
                                backgroundColor:
                                    colorScheme.surfaceContainerHighest,
                                side: BorderSide.none,
                                deleteIconColor: colorScheme.primary,
                                onDeleted: () => setState(() {
                                  _selectedDates.remove(date);
                                }),
                                visualDensity: VisualDensity.compact,
                              ),
                          ],
                        ),
                      ),
                    if (_datesError != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          _datesError!,
                          style: TextStyle(
                            color: colorScheme.error,
                            fontSize: AppFontSize.body,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Description (optional)',
                style: TextStyle(
                  color: colorScheme.onSurface,
                  fontSize: AppFontSize.body,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _descriptionController,
                maxLines: 3,
                maxLength: 300,
                style: TextStyle(
                  color: colorScheme.onSurface,
                  fontSize: AppFontSize.body,
                ),
                decoration: InputDecoration(
                  hintText: 'What would you like to plan together?',
                  hintStyle: TextStyle(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: AppFontSize.body,
                  ),
                  counterStyle: TextStyle(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: AppFontSize.small,
                  ),
                  alignLabelWithHint: true,
                  filled: true,
                  fillColor: colorScheme.surface,
                  contentPadding: const EdgeInsets.all(16),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide(color: colorScheme.outline),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide(color: colorScheme.outline),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide(
                      color: colorScheme.primary,
                      width: 1.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: colorScheme.primary,
                  foregroundColor: colorScheme.onPrimary,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: const Text(
                  'Create',
                  style: TextStyle(
                    fontSize: AppFontSize.body,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
