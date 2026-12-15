/// Whether the dashboard's `/api/status` agrees with the gateway process the
/// server's maintenance runner reported over the pinned SSH connection.
///
/// A dashboard reached without sign-in returns `gateway_pid`, and it must
/// match. A dashboard that requires sign-in never returns `gateway_pid`, not
/// even to a signed-in caller, so the PID confirmed over SSH stands, provided
/// the dashboard says the gateway is running. A PID that is present but
/// different, or missing without the sign-in reason, still fails.
bool gatewayStatusConfirmsRuntime(Map<dynamic, dynamic> status, int pid) {
  if (status['gateway_running'] != true) return false;
  if (!status.containsKey('gateway_pid') || status['gateway_pid'] == null) {
    return status['auth_required'] == true;
  }
  return status['gateway_pid'] == pid;
}
