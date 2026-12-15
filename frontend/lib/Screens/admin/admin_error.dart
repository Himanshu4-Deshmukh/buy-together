import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

String adminErrorMessage(Object error) {
  final status = error is DioException ? error.response?.statusCode : null;
  debugPrint('Admin request failed${status == null ? '' : ' (HTTP $status)'}.');
  if (status == 403) return 'You do not have access to this section';
  final data = error is DioException ? error.response?.data : null;
  final message = data is Map ? data['message'] : null;
  if (status == 404 &&
      error is DioException &&
      error.requestOptions.method == 'PATCH' &&
      error.requestOptions.path.endsWith('/token-amount') &&
      message is String &&
      message.startsWith('Cannot PATCH ')) {
    return 'Token amount API is missing from the deployed backend. Deploy the backend update and try again.';
  }
  if (message is List && message.isNotEmpty) return message.join('\n');
  if (message is String && message.trim().isNotEmpty) return message;
  if (status != null) return 'Request failed (HTTP $status).';
  return 'Could not connect. Check your connection and try again.';
}

class AdminLoadFailure extends StatelessWidget {
  const AdminLoadFailure({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    ),
  );
}
