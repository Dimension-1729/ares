#!/usr/bin/env bash
# Focused app + merged-group regression gate; no native build or live inference.
set -euo pipefail
cd "$(dirname "$0")/.."
unset PYTHONPATH
export TMPDIR="${ARES_TEST_TMPDIR:-$HOME/.hermes/cache/scratch}"
mkdir -p "$TMPDIR"
tests=(
  test/shared_chat_bridge_test.dart
  test/shared_chat_bridge_edges_test.dart
  test/shared_chat_bridge_ui_test.dart
  test/shared_chat_bridge_l10n_test.dart
  test/inline_bot_chat_test.dart
  test/agent_activity_test.dart
  test/agent_bubbles_test.dart
  test/chat_kanban_dock_test.dart
  test/composer_send_focus_test.dart
  test/group_workspace_l10n_test.dart
  test/nextgen_kanban_dock_test.dart
  test/nextgen_sidebar_agents_test.dart
  test/room_conversation_test.dart
  test/room_execution_feedback_test.dart
  test/room_send_recovery_test.dart
  test/prepared_image_composers_test.dart
  test/prepared_image_recovery_test.dart
  test/nextgen_canonical_controls_test.dart
  test/nextgen_remote_answered_request_test.dart
  test/ws_server_requests_test.dart
  test/ws_server_requests_clarify_images_test.dart
  test/events_handshake_review_fix_test.dart
  test/folded_reconnect_handshake_test.dart
  test/host_operations_screen_test.dart
  test/host_operations_localization_test.dart
  test/agent_mention_dispatch_test.dart
  test/large_attachment_test.dart
)
printf 'Shared bridge focused gate: %s test files\n' "${#tests[@]}"
if [[ "${1:-}" == '--list' ]]; then
  printf '%s\n' "${tests[@]}"
  exit 0
fi
exec flutter test --no-pub "${tests[@]}" --reporter expanded "$@"
