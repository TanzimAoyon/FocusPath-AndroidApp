import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/focuspath_colors.dart';
import '../../../../core/widgets/focuspath_avatar.dart';
import '../../../../core/widgets/focuspath_components.dart';
import '../../../state/domain/app_state_model.dart';
import '../../../state/domain/partner_models.dart';
import '../partner_controller.dart';

/// Bottom sheet modal matching `#partnerModal` ("Invite a study partner").
/// Searches `GET /api/users/search?q=` and sends invites via `POST /api/partners/invite`.
class PartnerInviteSheet extends ConsumerStatefulWidget {
  const PartnerInviteSheet({
    super.key,
    required this.goal,
  });

  final GoalSummary goal;

  @override
  ConsumerState<PartnerInviteSheet> createState() => _PartnerInviteSheetState();
}

class _PartnerInviteSheetState extends ConsumerState<PartnerInviteSheet> {
  final _searchController = TextEditingController();
  Timer? _debounce;
  List<PartnerProfile> _results = const [];
  bool _searching = false;
  String? _sendingUserId;
  String? _error;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    final trimmed = value.trim();
    if (trimmed.length < 2) {
      setState(() {
        _results = const [];
        _searching = false;
        _error = null;
      });
      return;
    }

    setState(() {
      _searching = true;
      _error = null;
    });

    _debounce = Timer(const Duration(milliseconds: 280), () async {
      try {
        final users =
            await ref.read(partnerControllerProvider.notifier).searchUsers(trimmed);
        if (!mounted || _searchController.text.trim() != trimmed) return;
        setState(() {
          _results = users;
          _searching = false;
        });
      } on ApiException catch (err) {
        if (!mounted) return;
        setState(() {
          _error = ApiClient.sanitizeMessage(
            err.message,
            statusCode: err.statusCode,
          );
          _searching = false;
        });
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _error = 'Could not search users right now.';
          _searching = false;
        });
      }
    });
  }

  Future<void> _sendInvite(PartnerProfile user) async {
    if (_sendingUserId != null) return;
    setState(() => _sendingUserId = user.userId);
    final err = await ref.read(partnerControllerProvider.notifier).sendInvite(
          receiverId: user.userId,
          goalId: widget.goal.id,
          goalTitle: widget.goal.title,
        );
    if (!mounted) return;
    setState(() => _sendingUserId = null);

    if (err != null) {
      setState(() => _error = err);
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.82,
          ),
          decoration: BoxDecoration(
            color: context.fp.card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: FocusPathColors.borderLine,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'CO-OP ACCOUNTABILITY',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: FocusPathColors.webDeepGreen,
                              letterSpacing: 1.4,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Invite a study partner',
                            style: theme.textTheme.headlineSmall,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'For goal: ${widget.goal.title}',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _searchController,
                  maxLength: 40,
                  autofocus: true,
                  onChanged: _onSearchChanged,
                  decoration: const InputDecoration(
                    labelText: 'Search by username or display name',
                    hintText: 'Enter at least 2 characters…',
                    prefixIcon: Icon(Icons.search_rounded),
                    counterText: '',
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _error!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: FocusPathColors.errorCoral,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Flexible(
                  child: _searching
                      ? const Padding(
                          padding: EdgeInsets.symmetric(vertical: 24),
                          child: Center(
                            child: CircularProgressIndicator(
                              color: FocusPathColors.primaryGreen,
                            ),
                          ),
                        )
                      : _results.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: FocusPathEmptyState(
                                icon: Icons.person_search_outlined,
                                title: _searchController.text.trim().length < 2
                                    ? 'Find a study partner'
                                    : 'No matching users found',
                                subtitle: _searchController.text.trim().length < 2
                                    ? 'Type at least two characters of a friend’s username or display name.'
                                    : 'Ask your friend to set their username in Profile so they appear in search.',
                              ),
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              itemCount: _results.length,
                              separatorBuilder: (_, _) =>
                                  const Divider(height: 1),
                              itemBuilder: (context, index) {
                                final user = _results[index];
                                final isSending = _sendingUserId == user.userId;
                                return Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 10),
                                  child: Row(
                                    children: [
                                      FocusPathAvatar(
                                        avatarKey: user.avatar,
                                        size: 42,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              user.displayName,
                                              style: theme.textTheme.titleSmall
                                                  ?.copyWith(
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                            if (user.username.isNotEmpty)
                                              Text(
                                                '@${user.username}',
                                                style: theme.textTheme.bodySmall,
                                              ),
                                          ],
                                        ),
                                      ),
                                      FocusPathButton(
                                        label: 'Invite',
                                        icon: Icons.send_rounded,
                                        compact: true,
                                        isLoading: isSending,
                                        onPressed: _sendingUserId != null
                                            ? null
                                            : () => _sendInvite(user),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
