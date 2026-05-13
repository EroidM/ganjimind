// lib/core/services/groq_service.dart
//
// GROQ API SERVICE — pure Dart, zero Flutter imports.
//
// Responsibilities:
//   1. Build the financial context string from live transaction data
//   2. Send messages to the Groq API (llama-3.3-70b-versatile)
//   3. Return typed results — never throws, always returns GroqResult
//
// SECURITY NOTE:
//   The API key is stored as a compile-time constant here.
//   For production, move it to a .env file loaded via flutter_dotenv,
//   or to a backend proxy so the key never ships in the APK.
//
// AI SAFETY RULE (from spec):
//   The AI must NEVER modify transaction data directly.
//   This service only returns text suggestions. The UI layer decides
//   whether to act on them — always with explicit user confirmation.

import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:logger/logger.dart';

import '../models/transaction_model.dart';
import '../providers/transaction_providers.dart';

// ─────────────────────────────────────────────────────────────────────────────
// CONSTANTS
// ─────────────────────────────────────────────────────────────────────────────

const String _kGroqApiKey  = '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';
const String _kGroqBaseUrl = 'https://api.groq.com/openai/v1/chat/completions';
const String _kModel       = 'llama-3.3-70b-versatile';
const int    _kMaxTokens   = 1024;
const int    _kTimeoutSecs = 30;

// ─────────────────────────────────────────────────────────────────────────────
// RESULT TYPE
// ─────────────────────────────────────────────────────────────────────────────

sealed class GroqResult {}

class GroqSuccess extends GroqResult {
  final String message;
  const GroqSuccess(this.message);
}

class GroqFailure extends GroqResult {
  final String error;
  final bool isNetworkError;
  const GroqFailure(this.error, {this.isNetworkError = false});
}

// ─────────────────────────────────────────────────────────────────────────────
// CHAT MESSAGE MODEL
// ─────────────────────────────────────────────────────────────────────────────

enum ChatRole { user, assistant, system }

class ChatMessage {
  final ChatRole role;
  final String content;
  final DateTime timestamp;

  ChatMessage({
    required this.role,
    required this.content,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  Map<String, String> toJson() => {
    'role':    role.name,
    'content': content,
  };
}

// ─────────────────────────────────────────────────────────────────────────────
// GROQ SERVICE
// ─────────────────────────────────────────────────────────────────────────────

class GroqService {
  GroqService._();
  static final GroqService instance = GroqService._();

  final Logger _log = Logger(printer: PrettyPrinter(methodCount: 0));

  // ── Main send method ──────────────────────────────────────────────────────

  /// Sends the full conversation history to Groq and returns the AI reply.
  ///
  /// [history]  — all previous messages in this session (user + assistant)
  /// [context]  — the financial context string (built from live data)
  ///
  /// The system prompt + context are prepended on every call.
  /// Groq is stateless — the full history must be sent each time.
  Future<GroqResult> send({
    required List<ChatMessage> history,
    required FinancialContext context,
  }) async {
    try {
      final messages = [
        _buildSystemMessage(context),
        ...history.map((m) => m.toJson()),
      ];

      final response = await http.post(
        Uri.parse(_kGroqBaseUrl),
        headers: {
          'Authorization': 'Bearer $_kGroqApiKey',
          'Content-Type':  'application/json',
        },
        body: jsonEncode({
          'model':       _kModel,
          'max_tokens':  _kMaxTokens,
          'temperature': 0.7,
          'messages':    messages,
        }),
      ).timeout(Duration(seconds: _kTimeoutSecs));

      if (response.statusCode == 200) {
        final data    = jsonDecode(response.body) as Map<String, dynamic>;
        final choices = data['choices'] as List<dynamic>;
        if (choices.isEmpty) return const GroqFailure('Empty response from API');
        final text = choices[0]['message']['content'] as String;
        _log.d('Groq response received (${text.length} chars)');
        return GroqSuccess(text.trim());
      }

      // Handle specific HTTP errors with helpful messages
      final errorBody = jsonDecode(response.body);
      final errorMsg  = errorBody['error']?['message'] ?? 'Unknown error';
      _log.e('Groq API error ${response.statusCode}: $errorMsg');

      return switch (response.statusCode) {
        401 => const GroqFailure('Invalid API key. Check your Groq credentials.'),
        429 => const GroqFailure('Rate limit reached. Please wait a moment and try again.'),
        503 => const GroqFailure('Groq API is temporarily unavailable. Try again shortly.'),
        _   => GroqFailure('API error ${response.statusCode}: $errorMsg'),
      };
    } on http.ClientException catch (e) {
      _log.e('Network error: $e');
      return GroqFailure(
        'Network error. Check your internet connection.',
        isNetworkError: true,
      );
    } catch (e) {
      _log.e('Unexpected error calling Groq: $e');
      return GroqFailure('Unexpected error: $e');
    }
  }

  // ── System prompt builder ─────────────────────────────────────────────────

  Map<String, String> _buildSystemMessage(FinancialContext ctx) {
    return {
      'role':    'system',
      'content': '''You are Ganjimind AI, a personal finance assistant for a Kenyan user.

FINANCIAL SNAPSHOT (current data):
- Total balance: ${ctx.totalBalance}
- Monthly income: ${ctx.monthlyIncome}
- Monthly expenses: ${ctx.monthlyExpenses}
- Daily spend today: ${ctx.dailySpend}
- Savings rate: ${ctx.savingsRatePct}%
- Top spending categories this month:
${ctx.topCategories}
- Recent transactions (last 5):
${ctx.recentTransactions}

YOUR ROLE:
- Analyze this user's spending patterns and give practical, actionable advice
- Answer questions about their finances using the data above
- Suggest ways to save money, reduce expenses, and hit their goals
- Help categorize transactions if asked
- Be conversational, warm, and concise — no walls of text
- Use KES (Kenyan Shillings) for all amounts
- NEVER invent transaction data not shown above
- NEVER suggest modifying data directly — always phrase suggestions as "you could..." or "consider..."
- If asked to add or delete a transaction, say you can help them do it but they must confirm in the app

Keep responses under 200 words unless the user asks for a detailed analysis.''',
    };
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// FINANCIAL CONTEXT
// ─────────────────────────────────────────────────────────────────────────────

/// Snapshot of the user's financial data passed to the AI as context.
/// Built once per conversation turn from live Riverpod providers.
class FinancialContext {
  final String totalBalance;
  final String monthlyIncome;
  final String monthlyExpenses;
  final String dailySpend;
  final String savingsRatePct;
  final String topCategories;
  final String recentTransactions;

  const FinancialContext({
    required this.totalBalance,
    required this.monthlyIncome,
    required this.monthlyExpenses,
    required this.dailySpend,
    required this.savingsRatePct,
    required this.topCategories,
    required this.recentTransactions,
  });

  /// Builds a FinancialContext from the app's live data.
  static FinancialContext fromState({
    required BalanceSummary summary,
    required Map<TransactionCategory, double> breakdown,
    required List<TransactionModel> recent,
  }) {
    // Top 5 categories by spend
    final sorted = breakdown.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topCats = sorted.take(5).map((e) {
      return '  • ${e.key.name}: KES ${e.value.toStringAsFixed(2)}';
    }).join('\n');

    // Last 5 transactions
    final recentStr = recent.take(5).map((t) {
      final sign = t.type == TransactionType.income ? '+' : '-';
      return '  • $sign KES ${t.amount.toStringAsFixed(2)} | ${t.category.name} | ${_fmtDate(t.timestamp)}';
    }).join('\n');

    final savingsRate = summary.savingsRate * 100;

    return FinancialContext(
      totalBalance:      'KES ${summary.totalBalance.toStringAsFixed(2)}',
      monthlyIncome:     'KES ${summary.monthlyIncome.toStringAsFixed(2)}',
      monthlyExpenses:   'KES ${summary.monthlyExpenses.toStringAsFixed(2)}',
      dailySpend:        'KES ${summary.dailySpend.toStringAsFixed(2)}',
      savingsRatePct:    savingsRate.toStringAsFixed(1),
      topCategories:     topCats.isEmpty ? '  • No expenses recorded this month' : topCats,
      recentTransactions: recentStr.isEmpty ? '  • No transactions yet' : recentStr,
    );
  }

  static String _fmtDate(DateTime dt) {
    return '${dt.day}/${dt.month}/${dt.year}';
  }
}
