// lib/features/insights/insights_screen.dart
// Full Groq AI chat interface — replaces Phase 4 placeholder

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/ai_providers.dart';
import '../../core/providers/transaction_providers.dart';
import '../../core/services/groq_service.dart';
import '../../core/utils/formatters.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/app_widgets.dart';

class InsightsScreen extends ConsumerStatefulWidget {
  const InsightsScreen({super.key});

  @override
  ConsumerState<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends ConsumerState<InsightsScreen> {
  final _controller = TextEditingController();
  final _scrollCtrl = ScrollController();
  final _focusNode  = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _scrollCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send(String text) async {
    if (text.trim().isEmpty) return;
    _controller.clear();
    _focusNode.unfocus();
    await ref.read(aiChatProvider.notifier).sendMessage(text);
    _scrollToBottom();
  }

  @override
  Widget build(BuildContext context) {
    final chatState = ref.watch(aiChatProvider);
    final summary   = ref.watch(balanceSummaryProvider);

    ref.listen<AiChatState>(aiChatProvider, (_, next) {
      if (next.messages.isNotEmpty) _scrollToBottom();
    });

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            _Header(
              onClear: chatState.hasMessages
                  ? () => ref.read(aiChatProvider.notifier).clearHistory()
                  : null,
            ),
            _SnapshotCard(summary: summary),
            Expanded(
              child: chatState.hasMessages
                  ? _MessageList(
                      messages:   chatState.messages,
                      isLoading:  chatState.isLoading,
                      scrollCtrl: _scrollCtrl,
                    )
                  : _EmptyState(onPromptTap: _send),
            ),
            if (chatState.errorMessage != null)
              _ErrorBanner(message: chatState.errorMessage!),
            _InputBar(
              controller: _controller,
              focusNode:  _focusNode,
              isLoading:  chatState.isLoading,
              onSend:     _send,
            ),
          ],
        ),
      ),
    );
  }
}

// ── Header ─────────────────────────────────────────────────────────────────

class _Header extends StatelessWidget {
  const _Header({required this.onClear});
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, 0),
      child: Row(
        children: [
          Container(
            width: 36, height: 36,
            decoration: BoxDecoration(
              color: const Color(0xFF7B61FF).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(color: const Color(0xFF7B61FF).withValues(alpha: 0.3)),
            ),
            child: const Icon(Icons.auto_awesome_rounded, color: Color(0xFF7B61FF), size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Ganjimind AI', style: AppTextStyles.titleLarge),
                Text('Llama 3.3 · 70B via Groq', style: AppTextStyles.label),
              ],
            ),
          ),
          if (onClear != null)
            IconButton(
              onPressed: onClear,
              icon: const Icon(Icons.refresh_rounded, color: AppColors.textMuted, size: 20),
              tooltip: 'Clear conversation',
              visualDensity: VisualDensity.compact,
            ),
        ],
      ),
    );
  }
}

// ── Snapshot card ──────────────────────────────────────────────────────────

class _SnapshotCard extends StatelessWidget {
  const _SnapshotCard({required this.summary});
  final BalanceSummary summary;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 10),
        child: Row(
          children: [
            _Stat('Balance', Formatters.currencyCompact(summary.totalBalance), AppColors.textPrimary),
            _VSep(),
            _Stat('Income', Formatters.currencyCompact(summary.monthlyIncome), AppColors.income),
            _VSep(),
            _Stat('Expenses', Formatters.currencyCompact(summary.monthlyExpenses), AppColors.expense),
            _VSep(),
            _Stat('Saved', '${(summary.savingsRate * 100).toStringAsFixed(0)}%', AppColors.brandLight),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, this.color);
  final String label, value;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(children: [
      Text(value,
          style: AppTextStyles.titleMedium.copyWith(
              color: color, fontFeatures: [const FontFeature.tabularFigures()]),
          maxLines: 1, overflow: TextOverflow.ellipsis),
      Text(label, style: AppTextStyles.label),
    ]),
  );
}

class _VSep extends StatelessWidget {
  @override
  Widget build(BuildContext context) =>
      Container(width: 0.5, height: 28, color: AppColors.border,
          margin: const EdgeInsets.symmetric(horizontal: 2));
}

// ── Empty state with suggested prompts ────────────────────────────────────

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onPromptTap});
  final void Function(String) onPromptTap;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        const SizedBox(height: AppSpacing.md),
        Center(
          child: Column(children: [
            const Icon(Icons.auto_awesome_rounded, color: Color(0xFF7B61FF), size: 36),
            const SizedBox(height: AppSpacing.sm),
            Text('Ask me anything about your finances',
                style: AppTextStyles.titleLarge.copyWith(color: AppColors.textSecondary),
                textAlign: TextAlign.center),
          ]),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text('Suggested', style: AppTextStyles.label),
        const SizedBox(height: AppSpacing.sm),
        ...AiChatNotifier.suggestedPrompts.asMap().entries.map(
          (e) => GestureDetector(
            onTap: () => onPromptTap(e.value),
            child: Container(
              margin: const EdgeInsets.only(bottom: AppSpacing.sm),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.border, width: 0.5),
              ),
              child: Row(
                children: [
                  const Icon(Icons.chat_bubble_outline_rounded,
                      size: 15, color: Color(0xFF7B61FF)),
                  const SizedBox(width: 10),
                  Expanded(child: Text(e.value, style: AppTextStyles.body)),
                  const Icon(Icons.arrow_forward_ios_rounded,
                      size: 12, color: AppColors.textMuted),
                ],
              ),
            ),
          ).animate().fadeIn(delay: Duration(milliseconds: 60 * e.key)),
        ),
      ],
    );
  }
}

// ── Message list ──────────────────────────────────────────────────────────

class _MessageList extends StatelessWidget {
  const _MessageList({required this.messages, required this.isLoading, required this.scrollCtrl});
  final List<ChatMessage> messages;
  final bool isLoading;
  final ScrollController scrollCtrl;

  @override
  Widget build(BuildContext context) => ListView.builder(
    controller: scrollCtrl,
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
    itemCount: messages.length + (isLoading ? 1 : 0),
    itemBuilder: (_, i) => i == messages.length
        ? const _TypingIndicator()
        : _Bubble(message: messages[i]),
  );
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message});
  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == ChatRole.user;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        mainAxisAlignment: isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isUser) ...[
            Container(
              width: 28, height: 28,
              decoration: BoxDecoration(
                color: const Color(0xFF7B61FF).withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.auto_awesome_rounded, color: Color(0xFF7B61FF), size: 14),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: GestureDetector(
              onLongPress: () {
                Clipboard.setData(ClipboardData(text: message.content));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Copied'),
                    duration: Duration(seconds: 1),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: isUser ? AppColors.brand : AppColors.surfaceHigh,
                  borderRadius: BorderRadius.only(
                    topLeft:     const Radius.circular(16),
                    topRight:    const Radius.circular(16),
                    bottomLeft:  Radius.circular(isUser ? 16 : 4),
                    bottomRight: Radius.circular(isUser ? 4 : 16),
                  ),
                  border: isUser ? null : Border.all(color: AppColors.border, width: 0.5),
                ),
                child: Text(
                  message.content,
                  style: AppTextStyles.body.copyWith(
                    color: isUser ? Colors.white : AppColors.textPrimary,
                    fontSize: 14, height: 1.5,
                  ),
                ),
              ),
            ),
          ),
          if (isUser) ...[
            const SizedBox(width: 8),
            Container(
              width: 28, height: 28,
              decoration: BoxDecoration(
                color: AppColors.brand.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.person_rounded, color: AppColors.brandLight, size: 14),
            ),
          ],
        ],
      ),
    ).animate().fadeIn(duration: 200.ms).slideY(begin: 0.05, end: 0);
  }
}

// ── Typing indicator ───────────────────────────────────────────────────────

class _TypingIndicator extends StatefulWidget {
  const _TypingIndicator();
  @override
  State<_TypingIndicator> createState() => _TypingState();
}

class _TypingState extends State<_TypingIndicator> with TickerProviderStateMixin {
  late final List<AnimationController> _ctrl;
  late final List<Animation<double>> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = List.generate(3, (i) => AnimationController(
        vsync: this, duration: const Duration(milliseconds: 500))
      ..repeat(reverse: true, period: Duration(milliseconds: 600 + i * 150)));
    _anim = _ctrl.map((c) =>
        Tween<double>(begin: 0, end: -5).animate(
            CurvedAnimation(parent: c, curve: Curves.easeInOut))).toList();
  }

  @override
  void dispose() {
    for (final c in _ctrl) c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    child: Row(
      children: [
        Container(
          width: 28, height: 28,
          decoration: BoxDecoration(
            color: const Color(0xFF7B61FF).withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.auto_awesome_rounded, color: Color(0xFF7B61FF), size: 14),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.surfaceHigh,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(16), topRight: Radius.circular(16),
              bottomLeft: Radius.circular(4), bottomRight: Radius.circular(16),
            ),
            border: Border.all(color: AppColors.border, width: 0.5),
          ),
          child: Row(
            children: List.generate(3, (i) => AnimatedBuilder(
              animation: _anim[i],
              builder: (_, __) => Transform.translate(
                offset: Offset(0, _anim[i].value),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  width: 6, height: 6,
                  decoration: const BoxDecoration(
                      color: AppColors.textMuted, shape: BoxShape.circle),
                ),
              ),
            )),
          ),
        ),
      ],
    ),
  );
}

// ── Error banner ──────────────────────────────────────────────────────────

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
    decoration: BoxDecoration(
      color: AppColors.expenseLight.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(AppRadius.sm),
      border: Border.all(color: AppColors.expense.withValues(alpha: 0.3), width: 0.5),
    ),
    child: Row(children: [
      const Icon(Icons.error_outline_rounded, color: AppColors.expense, size: 16),
      const SizedBox(width: 8),
      Expanded(child: Text(message,
          style: AppTextStyles.bodySmall.copyWith(color: AppColors.expense))),
    ]),
  );
}

// ── Input bar ─────────────────────────────────────────────────────────────

class _InputBar extends StatelessWidget {
  const _InputBar({
    required this.controller, required this.focusNode,
    required this.isLoading,  required this.onSend,
  });
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isLoading;
  final Future<void> Function(String) onSend;

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      border: Border(top: BorderSide(color: AppColors.border, width: 0.5)),
      color: AppColors.surface,
    ),
    padding: EdgeInsets.fromLTRB(
      AppSpacing.md, AppSpacing.sm, AppSpacing.sm,
      AppSpacing.sm + MediaQuery.of(context).viewInsets.bottom,
    ),
    child: Row(
      children: [
        Expanded(
          child: TextField(
            controller: controller,
            focusNode:  focusNode,
            enabled:    !isLoading,
            maxLines: 4, minLines: 1,
            textCapitalization: TextCapitalization.sentences,
            style: AppTextStyles.body,
            decoration: InputDecoration(
              hintText: isLoading ? 'Thinking…' : 'Ask about your finances…',
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  borderSide: const BorderSide(color: AppColors.border)),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  borderSide: const BorderSide(color: AppColors.border)),
              focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  borderSide: const BorderSide(color: Color(0xFF7B61FF), width: 1.5)),
            ),
            onSubmitted: isLoading ? null : onSend,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        isLoading
            ? Container(
                width: 44, height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFF7B61FF).withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Padding(
                  padding: EdgeInsets.all(12),
                  child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation(Color(0xFF7B61FF))),
                ),
              )
            : GestureDetector(
                onTap: () => onSend(controller.text),
                child: Container(
                  width: 44, height: 44,
                  decoration: const BoxDecoration(
                      color: Color(0xFF7B61FF), shape: BoxShape.circle),
                  child: const Icon(Icons.send_rounded,
                      color: Colors.white, size: 18),
                ),
              ),
      ],
    ),
  );
}
