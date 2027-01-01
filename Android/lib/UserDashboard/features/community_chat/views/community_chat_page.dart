import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/app_theme.dart';
import '../../../app/locale_controller.dart';
import '../models/chat_message_ui_model.dart';
import '../view_models/community_chat_view_model.dart';
import '../widgets/chat_message_bubble.dart';
import '../widgets/community_room_header.dart';

class CommunityChatPage extends StatefulWidget {
  const CommunityChatPage({
    super.key,
    required this.viewModel,
    this.roomTitleKey = 'chatTitle',
    this.roomAudienceKey = 'community',
    this.active = true,
    this.initialDraft = TextEditingValue.empty,
    this.onDraftChanged,
    this.onBack,
    this.roomIcon,
  });
  final IconData? roomIcon;
  final TextEditingValue initialDraft;
  final ValueChanged<TextEditingValue>? onDraftChanged;
  final VoidCallback? onBack;
  final bool active;
  final String roomTitleKey;
  final String roomAudienceKey;
  final CommunityChatViewModel viewModel;
  @override
  State<CommunityChatPage> createState() => _CommunityChatPageState();
}

class _CommunityChatPageState extends State<CommunityChatPage> {
  late final _input = TextEditingController.fromValue(widget.initialDraft);
  final _scroll = ScrollController();
  late final _focus = FocusNode(onKeyEvent: _onComposerKey);
  String? _lastMessageId;
  double? _viewportHeight;
  bool _unread = false;

  @override
  void initState() {
    super.initState();
    _input.addListener(_rememberDraft);
    final messages = widget.viewModel.messages;
    _lastMessageId = messages.isEmpty ? null : messages.last.id;
    widget.viewModel.addListener(_onMessagesChanged);
    _scroll.addListener(_onScroll);
    _scrollToLatest();
  }

  void _rememberDraft() => widget.onDraftChanged?.call(_input.value);

  @override
  void didUpdateWidget(covariant CommunityChatPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.viewModel != widget.viewModel) {
      oldWidget.viewModel.removeListener(_onMessagesChanged);
      widget.viewModel.addListener(_onMessagesChanged);
      final messages = widget.viewModel.messages;
      _lastMessageId = messages.isEmpty ? null : messages.last.id;
      _input.clear();
      _scrollToLatest();
    }
  }

  void _onScroll() {
    if (_unread && _scroll.hasClients && _scroll.position.extentAfter < 20) {
      setState(() => _unread = false);
    }
  }

  void _onMessagesChanged() {
    final messages = widget.viewModel.messages;
    final latest = messages.isEmpty ? null : messages.last;
    if (latest?.id == _lastMessageId) return;
    final follow =
        !_scroll.hasClients ||
        _scroll.position.extentAfter < 100 ||
        latest?.senderId == widget.viewModel.currentStudentId;
    _lastMessageId = latest?.id;
    if (follow) {
      _scrollToLatest(animate: true);
    } else {
      setState(() => _unread = true);
    }
  }

  void _scrollToLatest({bool animate = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || !_scroll.hasClients) return;
      if (_unread) setState(() => _unread = false);
      if (animate) {
        await _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      } else {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
      // Lazy layout can refine the extent after the newest bubble appears.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients && _scroll.position.extentAfter > 1) {
          _scroll.jumpTo(_scroll.position.maxScrollExtent);
        }
      });
    });
  }

  @override
  void dispose() {
    widget.viewModel.removeListener(_onMessagesChanged);
    _input.removeListener(_rememberDraft);
    _input.dispose();
    _scroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _guidelines() {
    final s = CampusStrings.of(context);
    showCampusSheet<void>(
      context: context,
      title: s.t('guidelines'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (key, icon) in const [
            ('ruleRespect', Icons.people_outline),
            ('rulePrivacy', Icons.lock_outline),
            ('ruleIncidents', Icons.flag_outlined),
            ('ruleEmergency', Icons.emergency_outlined),
          ])
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer
                    .withValues(alpha: .35),
                border: Border.all(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    icon,
                    size: 20,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      s.t(key),
                      style: const TextStyle(fontSize: 13, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
      footer: FilledButton(
        onPressed: () => Navigator.pop(context),
        child: Text(s.t('close')),
      ),
    );
  }

  Future<void> _loadOlder() async {
    final oldExtent = _scroll.hasClients
        ? _scroll.position.maxScrollExtent
        : 0.0;
    final oldOffset = _scroll.hasClients ? _scroll.offset : 0.0;
    await widget.viewModel.loadOlder();
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final delta = _scroll.position.maxScrollExtent - oldExtent;
      _scroll.jumpTo(
        (oldOffset + delta).clamp(0.0, _scroll.position.maxScrollExtent),
      );
    });
  }

  KeyEventResult _onComposerKey(FocusNode node, KeyEvent event) {
    if (event.logicalKey != LogicalKeyboardKey.enter &&
        event.logicalKey != LogicalKeyboardKey.numpadEnter) {
      return KeyEventResult.ignored;
    }
    // Let an input method finish composing a word before treating Enter as send.
    final value = _input.value;
    if (value.composing.isValid && !value.composing.isCollapsed) {
      return KeyEventResult.ignored;
    }
    if (event is KeyDownEvent) {
      if (HardwareKeyboard.instance.isShiftPressed) {
        final selection = value.selection.isValid
            ? value.selection
            : TextSelection.collapsed(offset: value.text.length);
        final text = value.text.replaceRange(
          selection.start,
          selection.end,
          '\n',
        );
        if (text.characters.length <= 1000) {
          _input.value = TextEditingValue(
            text: text,
            selection: TextSelection.collapsed(offset: selection.start + 1),
          );
        }
      } else {
        unawaited(_send());
      }
    }
    // Consume repeats and key-up too, so holding Enter cannot send twice.
    return KeyEventResult.handled;
  }

  Future<void> _queuedAction(ChatMessageUiModel message, bool retry) async {
    final s = CampusStrings.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.t(retry ? 'retry' : 'chatRemoveQueued')),
        content: Text(
          s.t(retry ? 'chatQueueRetryBody' : 'chatQueueRemoveBody'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(s.t('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(s.t('continue')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final action = retry
          ? widget.viewModel.retryQueuedMessage
          : widget.viewModel.removeQueuedMessage;
      await action?.call(message.id);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(s.t('tryAgain'))));
    }
  }

  Future<void> _send() async {
    if (!mounted || !widget.active) return;
    final text = _input.text;
    final vm = widget.viewModel;
    if (text.trim().isEmpty ||
        (vm.offline && !vm.queueOffline) ||
        vm.sending ||
        vm.loading ||
        vm.loadingOlder ||
        vm.hasError)
      return;
    final success = await widget.viewModel.send(text);
    if (!mounted) return;
    if (success) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      _input.clear();
      if (widget.active) {
        _focus.requestFocus();
        _scrollToLatest(animate: true);
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(CampusStrings.of(context).t('messageFailed')),
          action: SnackBarAction(
            label: CampusStrings.of(context).t('retry'),
            onPressed: _send,
          ),
        ),
      );
    }
  }

  Future<void> _block(ChatMessageUiModel message) async {
    final s = CampusStrings.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.t('blockSender')),
        content: Text(s.t('blockBody')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(s.t('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(s.t('blockSender')),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    var key = 'blockUnavailable';
    if (widget.viewModel.blockSender case final block?) {
      try {
        await block(message.senderId);
        key = 'blocked';
      } catch (_) {
        key = 'tryAgain';
      }
    }
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s.t(key))));
    }
  }

  Future<void> _report(ChatMessageUiModel message) async {
    final s = CampusStrings.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.t('reportMessageTitle')),
        content: Text(s.t('reportMessageBody')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(s.t('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(s.t('reportMessage')),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    var key = 'reportUnavailable';
    if (widget.viewModel.reportMessage case final callback?) {
      try {
        await callback(message);
        key = 'reportReceived';
      } catch (_) {
        key = 'tryAgain';
      }
    }
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(CampusStrings.of(context).t(key))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = CampusStrings.of(context);
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: ListenableBuilder(
            listenable: widget.viewModel,
            builder: (context, _) {
              final vm = widget.viewModel;
              final messages = vm.messages;
              return LayoutBuilder(
                builder: (context, constraints) {
                  if (_viewportHeight != constraints.maxHeight) {
                    final follow =
                        !_scroll.hasClients ||
                        _scroll.position.extentAfter < 100;
                    _viewportHeight = constraints.maxHeight;
                    if (follow) _scrollToLatest();
                  }
                  final compact = constraints.maxHeight < 500;
                  final minimumHeight =
                      300 *
                      MediaQuery.textScalerOf(context)
                          .scale(1)
                          .clamp(1, 2)
                          .toDouble();
                  final content = Column(
                    children: [
                      CommunityRoomHeader(
                        roomIcon: widget.roomIcon,
                        onBack: widget.onBack,
                        title: s.t(
                          widget.roomTitleKey == 'chatTitle' ||
                                  widget.roomTitleKey == 'studentGroup'
                              ? 'designCampusCommunity'
                              : widget.roomTitleKey,
                        ),
                        audience: s.t(
                          widget.roomTitleKey == 'chatTitle' ||
                                  widget.roomTitleKey == 'studentGroup'
                              ? 'designCommunitySubtitle'
                              : widget.roomAudienceKey,
                        ),
                        support:
                            widget.roomTitleKey == 'adminGroup' ||
                            widget.roomAudienceKey == 'privateSupportAudience',
                        compact: compact,
                        onRules: _guidelines,
                      ),
                      if (vm.offline)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          child: Text(
                            '${s.t(vm.queueOffline ? 'offlineChatQueued' : 'offlineChatReadOnly')}${vm.syncedAt == null ? '' : '\n${s.t('offlineLastSynced')}: ${s.date(vm.syncedAt!)}'}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      if (vm.liveStatus != ChatLiveStatus.off &&
                          vm.liveStatus != ChatLiveStatus.live)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 4,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                vm.liveStatus == ChatLiveStatus.live
                                    ? Icons.wifi
                                    : Icons.wifi_off,
                                size: 14,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  s.t(vm.liveStatus.labelKey),
                                  style: Theme.of(context).textTheme.labelSmall,
                                ),
                              ),
                              if (vm.liveStatus == ChatLiveStatus.interrupted &&
                                  vm.reconnectLive != null)
                                TextButton(
                                  key: const ValueKey('reconnect-chat'),
                                  onPressed: vm.reconnectLive,
                                  child: Text(s.t('retry')),
                                ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: vm.loading
                            ? StudentStatePanel(
                                icon: Icons.forum_outlined,
                                title: s.t('loadingMessages'),
                                message: '',
                                loading: true,
                              )
                            : vm.hasError
                            ? SingleChildScrollView(
                                child: StudentStatePanel(
                                  icon: Icons.cloud_off,
                                  title: s.t('loadError'),
                                  message: s.t('tryAgain'),
                                  action: s.t('retry'),
                                  onAction: vm.hasLoader ? vm.refresh : null,
                                ),
                              )
                            : messages.isEmpty
                            ? SingleChildScrollView(
                                child: StudentStatePanel(
                                  icon: Icons.forum_outlined,
                                  title: s.t('noMessages'),
                                  message: s.t('noMessagesBody'),
                                ),
                              )
                            : ListView.builder(
                                key: const ValueKey('chat-message-list'),
                                keyboardDismissBehavior:
                                    ScrollViewKeyboardDismissBehavior.onDrag,
                                controller: _scroll,
                                reverse: false,
                                padding: const EdgeInsets.fromLTRB(
                                  12,
                                  8,
                                  12,
                                  0,
                                ),
                                itemCount:
                                    messages.length +
                                    (vm.hasOlder || vm.olderError ? 1 : 0),
                                itemBuilder: (context, itemIndex) {
                                  final hasHeader =
                                      vm.hasOlder || vm.olderError;
                                  if (hasHeader && itemIndex == 0) {
                                    return TextButton(
                                      key: const ValueKey(
                                        'load-older-messages',
                                      ),
                                      onPressed: vm.loadingOlder || vm.syncing
                                          ? null
                                          : _loadOlder,
                                      child: Text(
                                        s.t(
                                          vm.loadingOlder
                                              ? 'loadingOlderMessages'
                                              : vm.olderError
                                              ? 'retryOlderMessages'
                                              : 'loadOlderMessages',
                                        ),
                                      ),
                                    );
                                  }
                                  final index = itemIndex - (hasHeader ? 1 : 0);
                                  final message = messages[index];
                                  final local = message.sentAt.toLocal();
                                  final previous = index == 0
                                      ? null
                                      : messages[index - 1];
                                  final previousDate = previous?.sentAt
                                      .toLocal();
                                  final newDay =
                                      previousDate == null ||
                                      DateUtils.dateOnly(previousDate) !=
                                          DateUtils.dateOnly(local);
                                  final grouped =
                                      !newDay &&
                                      previous?.senderId == message.senderId &&
                                      previous?.role == message.role &&
                                      message.sentAt
                                              .difference(previous!.sentAt)
                                              .inMinutes <
                                          5;
                                  final today = DateUtils.dateOnly(
                                    DateTime.now(),
                                  );
                                  final day = DateUtils.dateOnly(local);
                                  final label = day == today
                                      ? s.t('today')
                                      : day ==
                                            today.subtract(
                                              const Duration(days: 1),
                                            )
                                      ? s.t('yesterday')
                                      : s.date(local, time: false);
                                  return Column(
                                    key: ValueKey(message.id),
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      if (newDay)
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 12,
                                          ),
                                          child: Center(
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 12,
                                                    vertical: 5,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .primaryContainer,
                                                borderRadius:
                                                    BorderRadius.circular(20),
                                              ),
                                              child: Text(
                                                label,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .labelSmall
                                                    ?.copyWith(
                                                      fontSize: 11,
                                                      color: Theme.of(context)
                                                          .colorScheme
                                                          .onPrimaryContainer,
                                                    ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ChatMessageBubble(
                                        grouped: grouped,
                                        message: message,
                                        isMine:
                                            message.senderId ==
                                            vm.currentStudentId,
                                        onRetry: vm.retryQueuedMessage == null
                                            ? null
                                            : () =>
                                                  _queuedAction(message, true),
                                        onRemove: vm.removeQueuedMessage == null
                                            ? null
                                            : () =>
                                                  _queuedAction(message, false),
                                        onReport: () => _report(message),
                                        onBlock: message.senderId.isEmpty
                                            ? null
                                            : () => _block(message),
                                      ),
                                    ],
                                  );
                                },
                              ),
                      ),
                      if (_unread)
                        TextButton.icon(
                          key: const ValueKey('new-messages'),
                          onPressed: () => _scrollToLatest(animate: true),
                          icon: const Icon(Icons.arrow_downward),
                          label: Text(s.t('newMessages')),
                        ),

                      SafeArea(
                        top: false,
                        child: Container(
                          key: const ValueKey('community-composer'),
                          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.surface,
                            border: Border(
                              top: BorderSide(
                                color: Theme.of(context)
                                    .colorScheme
                                    .outlineVariant,
                              ),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(
                                child: TextField(
                                  key: const ValueKey('chat-input'),
                                  controller: _input,
                                  focusNode: _focus,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    height: 1.35,
                                  ),
                                  keyboardType: TextInputType.multiline,
                                  keyboardAppearance: Theme.of(context)
                                      .brightness,
                                  textInputAction: TextInputAction.send,
                                  onEditingComplete: () {},
                                  onSubmitted: (_) => _send(),
                                  onTapAlwaysCalled: true,
                                  onTap: () {
                                    _focus.requestFocus();
                                    // Reopen the IME even after Android Back hid it
                                    // while this field retained focus.
                                    SystemChannels.textInput.invokeMethod<void>(
                                      'TextInput.show',
                                    );
                                  },
                                  enabled: !vm.sending,
                                  minLines: 1,
                                  maxLines: compact ? 2 : 4,
                                  maxLength: 1000,
                                  textCapitalization:
                                      TextCapitalization.sentences,
                                  decoration: InputDecoration(
                                    hintText: s.t(
                                      widget.roomAudienceKey ==
                                              'privateSupportAudience'
                                          ? 'referenceMessage'
                                          : 'designMessageCommunity',
                                    ),
                                    counterText: '',
                                    isDense: true,
                                    filled: true,
                                    fillColor: Theme.of(context)
                                        .colorScheme
                                        .surfaceContainerLow,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 12,
                                    ),
                                    focusedBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(26),
                                      borderSide: BorderSide(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary,
                                        width: 1.4,
                                      ),
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(26),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(26),
                                      borderSide: BorderSide(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .outlineVariant,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              ValueListenableBuilder<TextEditingValue>(
                                valueListenable: _input,
                                builder: (context, value, _) =>
                                    IconButton.filled(
                                      key: const ValueKey('send-message'),
                                      style: IconButton.styleFrom(
                                        minimumSize: const Size(48, 48),
                                        shape: const CircleBorder(),
                                      ),
                                      onPressed:
                                          (vm.offline && !vm.queueOffline) ||
                                              vm.sending ||
                                              vm.loadingOlder ||
                                              vm.loading ||
                                              vm.hasError ||
                                              value.text.trim().isEmpty
                                          ? null
                                          : _send,
                                      tooltip: s.t('send'),
                                      icon: vm.sending
                                          ? const SizedBox(
                                              width: 22,
                                              height: 22,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            )
                                          : const Icon(
                                              Icons.send_rounded,
                                              size: 21,
                                            ),
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                  // On a short landscape screen or with the keyboard visible,
                  // keep the composer reachable without clipping enlarged text.
                  if (constraints.maxHeight < minimumHeight) {
                    return SingleChildScrollView(
                      reverse: true,
                      child: SizedBox(height: minimumHeight, child: content),
                    );
                  }
                  return content;
                },
              );
            },
          ),
        ),
      ),
    );
  }
}
