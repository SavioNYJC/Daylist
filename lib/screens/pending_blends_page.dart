import 'package:daylist/components/app_snack_bar.dart';
import 'package:daylist/transitions/route_transition_observer.dart';
import 'package:daylist/components/glass.dart';
import 'package:daylist/components/profile_avatar.dart';
import 'package:daylist/components/centered_refresh_indicator.dart';
import 'package:daylist/components/custom_app_bar.dart';
import 'package:daylist/services/blend_service.dart';
import 'package:daylist/utils/themes.dart';
import 'package:daylist/utils/user_facing_error.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:daylist/components/app_icon.dart';

typedef PendingBlendsLoader = Future<BlendHomeData> Function();
typedef PendingBlendResponder = Future<void> Function(
  BlendConnection invitation, {
  required bool accept,
});
typedef PendingBlendDeleter = Future<void> Function(BlendConnection invitation);

class PendingBlendsPage extends StatefulWidget {
  const PendingBlendsPage({
    super.key,
    this.blendLoader,
    this.responder,
    this.invitationDeleter,
  });

  final PendingBlendsLoader? blendLoader;
  final PendingBlendResponder? responder;
  final PendingBlendDeleter? invitationDeleter;

  @override
  State<PendingBlendsPage> createState() => _PendingBlendsPageState();
}

class _PendingBlendsPageState extends State<PendingBlendsPage> {
  late Future<BlendHomeData> _pendingFuture = afterRouteTransitions(
    _loadPending(),
  );
  bool _isResponding = false;
  final Set<String> _deletingInvitationKeys = {};

  BlendService get _blendService => BlendService(Supabase.instance.client);

  Future<BlendHomeData> _loadPending() =>
      widget.blendLoader?.call() ?? _blendService.loadHomeData();

  String _errorMessage(Object? error) {
    if (error is BlendServiceException) return error.message;
    return userFacingError(error);
  }

  void _reload() {
    setState(() {
      _pendingFuture = _loadPending();
    });
  }

  Future<void> _refreshPending() {
    final future = _loadPending();
    setState(() {
      _pendingFuture = future;
    });
    return future.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {
        if (mounted) _showMessage(_errorMessage(error));
      },
    );
  }

  Future<void> _respond(
    BlendConnection invitation, {
    required bool accept,
  }) async {
    setState(() => _isResponding = true);
    try {
      if (widget.responder case final responder?) {
        await responder(invitation, accept: accept);
      } else {
        await _blendService.respondToInvitation(invitation, accept: accept);
      }
      if (!mounted) return;
      _showMessage(
        accept ? 'Blend invitation accepted.' : 'Blend invitation declined.',
      );
      _reload();
    } on BlendServiceException catch (error) {
      if (mounted) _showMessage(error.message);
    } on PostgrestException catch (error) {
      debugPrint('Responding to blend invitation failed: $error');
      if (mounted) _showMessage(userFacingError(error));
    } finally {
      if (mounted) setState(() => _isResponding = false);
    }
  }

  Future<void> _deleteInvitation(BlendConnection invitation) async {
    final invitationKey = '${invitation.user1Id}:${invitation.user2Id}';
    if (_deletingInvitationKeys.contains(invitationKey)) return;

    setState(() => _deletingInvitationKeys.add(invitationKey));
    try {
      if (widget.invitationDeleter case final deleter?) {
        await deleter(invitation);
      } else {
        await _blendService.deleteInvitation(invitation);
      }
      if (!mounted) return;
      _showMessage('Blend invitation deleted.');
      _reload();
    } catch (error) {
      debugPrint('Deleting blend invitation failed: $error');
      if (mounted) _showMessage(_errorMessage(error));
    } finally {
      if (mounted) {
        setState(() => _deletingInvitationKeys.remove(invitationKey));
      }
    }
  }

  void _showMessage(String message) => showAppSnackBar(context, message);

  List<String> _dateSummary(BlendConnection invitation) {
    if (invitation.selectedDates.isEmpty) return ['No dates specified'];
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
    final dates = invitation.selectedDates
        .map((date) => '${date.day} ${months[date.month - 1]}')
        .toList();
    return dates;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // No text fields here: don't re-lay out the page while a sheet's
      // keyboard slides in over it.
      resizeToAvoidBottomInset: false,
      appBar: const CustomAppbar(
        title: 'Pending blends',
        useLiquidGlassBackButton: false,
      ),
      body: SafeArea(
        child: ScrollConfiguration(
          behavior: const MaterialScrollBehavior().copyWith(overscroll: false),
          child: FutureBuilder<BlendHomeData>(
            future: _pendingFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _errorMessage(snapshot.error),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        TextButton(
                          onPressed: _reload,
                          child: const Text('Try again'),
                        ),
                      ],
                    ),
                  ),
                );
              }

              final data = snapshot.data ?? const BlendHomeData();
              if (data.incoming.isEmpty && data.outgoing.isEmpty) {
                return CenteredRefreshIndicator(
                  onRefresh: _refreshPending,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      SizedBox(
                        height: MediaQuery.sizeOf(context).height * 0.52,
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AppIcon(
                                  Icons.mark_email_read_outlined,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                  size: 48,
                                ),
                                SizedBox(height: 12),
                                Text(
                                  'No pending invitations',
                                  style: TextStyle(
                                    fontSize: AppFontSize.title,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                SizedBox(height: 8),
                                Text(
                                  'Blend invitations you send or receive will appear here.',
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }

              return CenteredRefreshIndicator(
                onRefresh: _refreshPending,
                // The invitation cards share one screen copy.
                child: GlassGroup(
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                    children: [
                      const Text(
                        'Review the blend requests you have received and sent.',
                        style: TextStyle(fontSize: AppFontSize.body),
                      ),
                      const SizedBox(height: 24),
                      if (data.incoming.isNotEmpty) ...[
                        _SectionHeading(
                          title: 'Received',
                          count: data.incoming.length,
                        ),
                        for (final invitation in data.incoming)
                          _IncomingInvitationCard(
                            invitation: invitation,
                            isResponding: _isResponding,
                            isDeleting: _deletingInvitationKeys.contains(
                              '${invitation.user1Id}:${invitation.user2Id}',
                            ),
                            dateSummary: _dateSummary(invitation),
                            onAccept: () => _respond(invitation, accept: true),
                            onDecline: () =>
                                _respond(invitation, accept: false),
                            onDelete: () => _deleteInvitation(invitation),
                          ),
                      ],
                      if (data.outgoing.isNotEmpty) ...[
                        if (data.incoming.isNotEmpty)
                          const SizedBox(height: 12),
                        _SectionHeading(
                          title: 'Sent',
                          count: data.outgoing.length,
                        ),
                        for (final invitation in data.outgoing)
                          _OutgoingInvitationCard(
                            invitation: invitation,
                            dates: _dateSummary(invitation),
                            isDeleting: _deletingInvitationKeys.contains(
                              '${invitation.user1Id}:${invitation.user2Id}',
                            ),
                            onDelete: () => _deleteInvitation(invitation),
                          ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: AppFontSize.title,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '$count',
              style: const TextStyle(
                fontSize: AppFontSize.small,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _IncomingInvitationCard extends StatelessWidget {
  const _IncomingInvitationCard({
    required this.invitation,
    required this.isResponding,
    required this.isDeleting,
    required this.dateSummary,
    required this.onAccept,
    required this.onDecline,
    required this.onDelete,
  });

  final BlendConnection invitation;
  final bool isResponding;
  final bool isDeleting;
  final List<String> dateSummary;
  final VoidCallback onAccept;
  final VoidCallback onDecline;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassLens(
        style: Theme.of(context).brightness == Brightness.dark
            ? opaqueCardStyleFor(context)
            : glassCardStyle,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  ProfileAvatar(
                    username: invitation.otherUsername,
                    avatar: invitation.otherAvatar,
                    radius: 23,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          invitation.otherUsername,
                          style: const TextStyle(
                            fontSize: AppFontSize.large,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        const Text(
                          'Invited you to blend',
                          style: TextStyle(fontSize: AppFontSize.small),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Delete invitation',
                    onPressed: isResponding || isDeleting ? null : onDelete,
                    icon: AppIcon(
                      Icons.delete_outline,
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _InvitationDateDetails(dates: dateSummary),
              if (invitation.description?.isNotEmpty == true) ...[
                const SizedBox(height: 12),
                Text(
                  invitation.description!,
                  style: const TextStyle(fontSize: AppFontSize.body),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: isResponding || isDeleting ? null : onDecline,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFB3261E),
                        side: const BorderSide(color: Color(0xFFB3261E)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: const Text('Decline'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: isResponding || isDeleting ? null : onAccept,
                      style: FilledButton.styleFrom(
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        foregroundColor: Theme.of(context)
                            .colorScheme
                            .onPrimary,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: const Text('Accept'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OutgoingInvitationCard extends StatelessWidget {
  const _OutgoingInvitationCard({
    required this.invitation,
    required this.dates,
    required this.isDeleting,
    required this.onDelete,
  });

  final BlendConnection invitation;
  final List dates;
  final bool isDeleting;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassLens(
        style: Theme.of(context).brightness == Brightness.dark
            ? glassButtonStyle.copyWith(color: const Color(0xFF34323D))
            : glassButtonStyle,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  ProfileAvatar(
                    username: invitation.otherUsername,
                    avatar: invitation.otherAvatar,
                    radius: 23,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          invitation.otherUsername,
                          style: const TextStyle(
                            fontSize: AppFontSize.large,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .tertiaryContainer,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text(
                            'Pending',
                            style: TextStyle(
                              fontSize: AppFontSize.small,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: IconButton(
                      tooltip: 'Delete invitation',
                      onPressed: isDeleting ? null : onDelete,
                      icon: AppIcon(
                        Icons.delete_outline,
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _InvitationDateDetails(dates: dates),
              if (invitation.description?.isNotEmpty == true) ...[
                const SizedBox(height: 8),
                Text(
                  invitation.description!,
                  style: const TextStyle(fontSize: AppFontSize.small),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _InvitationDateDetails extends StatelessWidget {
  const _InvitationDateDetails({required this.dates});

  final List dates;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
      ),

      child: ListView.separated(
        itemBuilder: (context, index) => Row(
          children: [
            AppIcon(Icons.calendar_today_outlined, size: 18),
            SizedBox(width: 8),
            Text(dates[index], style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
        separatorBuilder: (context, index) => SizedBox(height: 8),
        itemCount: dates.length,
        shrinkWrap: true,
      ),
    );
  }
}
