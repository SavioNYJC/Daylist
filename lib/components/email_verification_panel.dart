import 'dart:async';

import 'package:daylist/components/app_icon.dart';
import 'package:material_ui/material_ui.dart';

typedef PanelMessage = ({String text, bool isError});

/// Shown while an email change waits for the user to open the confirmation
/// link. The page re-checks on its own when the app returns to the
/// foreground; [onCheck] is the manual fallback.
class EmailVerificationPanel extends StatefulWidget {
  const EmailVerificationPanel({
    super.key,
    required this.pendingEmail,
    required this.onCheck,
    required this.onResend,
    required this.onDismiss,
  });

  final String pendingEmail;

  /// Returns a message to show, or null when the change is complete.
  final Future<PanelMessage?> Function() onCheck;

  /// Returns an error message, or null when a new email was sent.
  final Future<String?> Function() onResend;

  /// Hides the panel and keeps the current email.
  final VoidCallback onDismiss;

  @override
  State<EmailVerificationPanel> createState() => _EmailVerificationPanelState();
}

class _EmailVerificationPanelState extends State<EmailVerificationPanel> {
  // Supabase refuses a new email-change message within 60 seconds.
  static const _resendCooldown = 60;

  bool _isBusy = false;
  PanelMessage? _message;
  int _cooldown = _resendCooldown;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startCooldown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    _cooldown = _resendCooldown;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return timer.cancel();
      setState(() => _cooldown--);
      if (_cooldown <= 0) timer.cancel();
    });
  }

  Future<void> _run(Future<PanelMessage?> Function() action) async {
    if (_isBusy) return;
    setState(() {
      _isBusy = true;
      _message = null;
    });
    final message = await action();
    if (!mounted) return;
    setState(() {
      _isBusy = false;
      _message = message;
    });
  }

  Future<void> _resend() => _run(() async {
    final error = await widget.onResend();
    if (error != null) return (text: error, isError: true);
    _startCooldown();
    return (text: 'A new link is on its way.', isError: false);
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.secondaryContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              AppIcon(Icons.mark_email_read_outlined),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Confirm your new email',
                  style: textTheme.titleSmall,
                ),
              ),
              IconButton(
                tooltip: 'Keep current email',
                visualDensity: VisualDensity.compact,
                onPressed: _isBusy ? null : widget.onDismiss,
                icon: AppIcon(Icons.close, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'We sent a confirmation link to '),
                TextSpan(
                  text: widget.pendingEmail,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const TextSpan(
                  text:
                      '. Open it on any device; this page updates when you '
                      'come back. Your email stays the same until then.',
                ),
              ],
            ),
            style: textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: _message == null
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      _message!.text,
                      style: textTheme.bodyMedium?.copyWith(
                        color: _message!.isError
                            ? colors.error
                            : colors.onSurfaceVariant,
                      ),
                    ),
                  ),
          ),
          const SizedBox(height: 14),
          FilledButton.tonal(
            onPressed: _isBusy ? null : () => _run(widget.onCheck),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: _isBusy
                  ? const SizedBox.square(
                      key: ValueKey('busy'),
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text("I've opened the link", key: ValueKey('check')),
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            children: [
              TextButton(
                onPressed: _isBusy ? null : widget.onDismiss,
                child: const Text('Keep current email'),
              ),
              TextButton(
                onPressed: _isBusy || _cooldown > 0 ? null : _resend,
                child: Text(
                  _cooldown > 0 ? 'Resend in ${_cooldown}s' : 'Resend link',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
