// lib/core/providers/ai_providers.dart
//
// AI CHAT PROVIDERS — Riverpod state for the Groq conversation.
//
// Separation of concerns:
//   - GroqService (core/services) handles HTTP — no Flutter, no state
//   - AiChatNotifier (here) owns conversation state — no HTTP
//   - InsightsScreen (features/insights) renders state — no business logic
//
// The notifier holds the full message history for the current session.
// History is in-memory only — not persisted to Hive (conversations are ephemeral).
// If persistence is needed later, add a Hive box in Phase 5.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart'; // Riverpod 3.x: StateNotifier lives here

import '../services/groq_service.dart';
import '../providers/transaction_providers.dart';

// ─────────────────────────────────────────────────────────────────────────────
// STATE
// ─────────────────────────────────────────────────────────────────────────────

class AiChatState {
  final List<ChatMessage> messages;
  final bool isLoading;
  final String? errorMessage;

  const AiChatState({
    this.messages    = const [],
    this.isLoading   = false,
    this.errorMessage,
  });

  AiChatState copyWith({
    List<ChatMessage>? messages,
    bool? isLoading,
    String? errorMessage,
  }) {
    return AiChatState(
      messages:     messages     ?? this.messages,
      isLoading:    isLoading    ?? this.isLoading,
      errorMessage: errorMessage,  // always overwrite (null clears it)
    );
  }

  bool get hasMessages => messages.isNotEmpty;
}

// ─────────────────────────────────────────────────────────────────────────────
// NOTIFIER
// ─────────────────────────────────────────────────────────────────────────────

class AiChatNotifier extends StateNotifier<AiChatState> {
  final GroqService _groq;
  final Ref _ref;

  AiChatNotifier(this._groq, this._ref) : super(const AiChatState());

  // ── Send a user message ───────────────────────────────────────────────────

  Future<void> sendMessage(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    // 1. Add user message to history immediately (optimistic UI)
    final userMsg = ChatMessage(role: ChatRole.user, content: trimmed);
    state = state.copyWith(
      messages:  [...state.messages, userMsg],
      isLoading: true,
      errorMessage: null,
    );

    // 2. Build financial context from current live data
    final summary   = _ref.read(balanceSummaryProvider);
    final breakdown = _ref.read(categoryBreakdownProvider);
    final recent    = _ref.read(allTransactionsProvider);

    final context = FinancialContext.fromState(
      summary:   summary,
      breakdown: breakdown,
      recent:    recent,
    );

    // 3. Call Groq — pass full history (user + assistant turns only)
    final result = await _groq.send(
      history: state.messages, // includes the user message we just added
      context: context,
    );

    // 4. Handle result
    switch (result) {
      case GroqSuccess(:final message):
        final assistantMsg = ChatMessage(
          role:    ChatRole.assistant,
          content: message,
        );
        state = state.copyWith(
          messages:  [...state.messages, assistantMsg],
          isLoading: false,
        );

      case GroqFailure(:final error):
        state = state.copyWith(
          isLoading:    false,
          errorMessage: error,
        );
    }
  }

  // ── Suggested prompts ─────────────────────────────────────────────────────

  /// Pre-built prompts shown when the chat is empty.
  /// These give users a starting point — removes blank-screen anxiety.
  static const List<String> suggestedPrompts = [
    'How is my spending this month?',
    'Where am I spending the most money?',
    'How much can I save this month?',
    'Am I on track with my budget?',
    'What are my biggest expense categories?',
    'Give me tips to reduce my expenses',
  ];

  // ── Clear conversation ────────────────────────────────────────────────────

  void clearHistory() {
    state = const AiChatState();
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// PROVIDER
// ─────────────────────────────────────────────────────────────────────────────

final aiChatProvider =
    StateNotifierProvider<AiChatNotifier, AiChatState>((ref) {
  return AiChatNotifier(GroqService.instance, ref);
});
