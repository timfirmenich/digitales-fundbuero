import 'dart:async';

import 'package:flutter/material.dart';
import 'package:fundbuero_shared/chat_message.dart';
import 'package:fundbuero_shared/ownership_claim.dart';

import 'fundbuero_api.dart';
import 'item_form.dart' show displayDate;

class ChatPage extends StatefulWidget {
  const ChatPage({super.key, required this.api, required this.claim});
  final FundbueroApi api;
  final OwnershipClaim claim;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _draft = TextEditingController();
  final _scroll = ScrollController();
  final List<ChatMessage> _messages = [];
  Timer? _timer;
  int _cursor = 0;
  bool _loading = true;
  bool _fetching = false;
  bool _sending = false;
  bool _unavailable = false;
  String? _loadError;
  String? _sendError;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (mounted &&
          ModalRoute.of(context)?.isCurrent == true &&
          (WidgetsBinding.instance.lifecycleState == null ||
              WidgetsBinding.instance.lifecycleState ==
                  AppLifecycleState.resumed)) {
        _load();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _draft.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _stopIfUnavailable(ApiException error) {
    if ([401, 403, 404, 409].contains(error.statusCode)) {
      _unavailable = true;
      _messages.clear();
      _timer?.cancel();
    }
  }

  void _merge(List<ChatMessage> messages, {required bool follow}) {
    if (_unavailable) return;
    final ids = _messages.map((message) => message.id).toSet();
    final added = messages.where((message) => ids.add(message.id)).toList();
    if (added.isEmpty) return;
    setState(() {
      _messages.addAll(added);
      _messages.sort((a, b) => a.id.compareTo(b.id));
    });
    if (follow) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients) {
          _scroll.jumpTo(_scroll.position.maxScrollExtent);
        }
      });
    }
  }

  Future<void> _load() async {
    if (_fetching || _unavailable) return;
    _fetching = true;
    final follow = !_scroll.hasClients || _scroll.position.extentAfter < 100;
    try {
      List<ChatMessage> batch;
      do {
        batch = await widget.api.listMessages(widget.claim.id, after: _cursor);
        if (!mounted || _unavailable) return;
        // Only reads advance the cursor: sending must not skip unread messages.
        if (batch.isNotEmpty) _cursor = batch.last.id;
        _merge(batch, follow: follow);
      } while (batch.length == 100 && mounted);
      if (mounted) setState(() => _loadError = null);
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _loadError = error.message;
          _stopIfUnavailable(error);
        });
      }
    } finally {
      _fetching = false;
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _send() async {
    final text = _draft.text.trim();
    if (_sending || _unavailable || text.isEmpty) return;
    setState(() {
      _sending = true;
      _sendError = null;
    });
    try {
      final message = await widget.api.sendMessage(widget.claim.id, text);
      if (!mounted || _unavailable) return;
      _draft.clear();
      _merge([message], follow: true);
      await _load();
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _sendError = error.message;
          _stopIfUnavailable(error);
        });
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  String _timestamp(DateTime date) {
    final local = date.toLocal();
    return '${displayDate(local)} · ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final mine = widget.api.session?.user.id;
    final partner = mine == widget.claim.claimantId
        ? widget.claim.creatorName
        : widget.claim.claimantName;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Übergabe-Chat'),
        actions: [
          IconButton(
            tooltip: 'Nachrichten aktualisieren',
            onPressed: _unavailable ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.claim.itemTitle,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text(
                      'Privater Chat mit ${partner ?? 'der anderen Person'}',
                    ),
                    const Text(
                      'Vereinbart hier Ort und Zeit für die Übergabe.',
                    ),
                  ],
                ),
              ),
              if (_loadError != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _loadError!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                      if (!_unavailable)
                        TextButton(
                          onPressed: _load,
                          child: const Text('Erneut laden'),
                        ),
                    ],
                  ),
                ),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _messages.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            _unavailable
                                ? 'Dieser Chat ist nicht mehr verfügbar.'
                                : 'Noch keine Nachrichten. Schlag einen Treffpunkt und eine Uhrzeit vor.',
                          ),
                        ),
                      )
                    : ListView.builder(
                        controller: _scroll,
                        padding: const EdgeInsets.all(16),
                        itemCount: _messages.length,
                        itemBuilder: (context, index) {
                          final message = _messages[index];
                          final own = message.senderId == mine;
                          return Align(
                            key: ValueKey(message.id),
                            alignment: own
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: Container(
                              constraints: const BoxConstraints(maxWidth: 620),
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: own
                                    ? Theme.of(context)
                                          .colorScheme
                                          .primaryContainer
                                    : Theme.of(context)
                                          .colorScheme
                                          .surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    message.senderName,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelLarge,
                                  ),
                                  const SizedBox(height: 4),
                                  SelectableText(message.text),
                                  const SizedBox(height: 4),
                                  Text(
                                    _timestamp(message.createdAt),
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
              if (_sendError != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    _sendError!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _draft,
                          enabled: !_sending && !_unavailable,
                          minLines: 1,
                          maxLines: 4,
                          maxLength: 2000,
                          decoration: const InputDecoration(
                            labelText: 'Nachricht',
                            hintText: 'Wo und wann passt es dir?',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ValueListenableBuilder<TextEditingValue>(
                        valueListenable: _draft,
                        builder: (_, value, _) => IconButton.filled(
                          tooltip: 'Nachricht senden',
                          onPressed:
                              _sending ||
                                  _unavailable ||
                                  value.text.trim().isEmpty
                              ? null
                              : _send,
                          icon: _sending
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.send),
                        ),
                      ),
                    ],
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
