import { dashboardCache, dashboardSession } from '../../../lib/dashboard-session';
import { dashboardAccess, record } from '../../../lib/marketplace-dashboard';
import { callBillingFunction, callRpc } from '../../../lib/website-session';
import { uuidHint } from '../../../lib/website-rules';
import { guardFailure, guardMutation, readBoundedJson } from '../../../lib/website-guard';

const fail = (status: number) => ({ ok: false as const, status });

export async function POST(request: Request) {
  const limit = 70000;
  const guard = guardMutation(request, { policy: 'session', maxBytes: limit });
  if (!guard.ok) return guardFailure(guard);
  const body = await readBoundedJson(request, limit);
  const args = body.ok ? record(body.body) : null;
  if (!args || (args.role !== 'seller' && args.role !== 'buyer')) return Response.json(fail(400), { status: 400, headers: dashboardCache });
  return dashboardSession(async (config, token) => {
    const access = await dashboardAccess(config, token);
    if (!access.ok) return access;
    if (!access.roles.includes(args.role as 'buyer' | 'seller')) return fail(403);
    const action = args.action;
    const id = uuidHint(args.id);
    const key = uuidHint(args.key);
    const mode = args.mode;
    const input: Record<string, unknown> = { protocol: 2 };
    if (action !== 'invite' && action !== 'incoming' && !id) return fail(400);
    if (id) input.call_id = id;
    if (action === 'invite' || action === 'accept') {
      if (mode !== 'voice' && mode !== 'video') return fail(400);
      input.mode = mode;
    }
    if (action === 'invite') {
      const conversation = uuidHint(args.conversation);
      if (!key || !conversation) return fail(400);
      const thread = await callRpc(config, token, 'chat_conversation', { p_conversation: conversation });
      const members = thread.ok ? record(thread.data)?.members : null;
      if (!Array.isArray(members) || !members.some(row => row.user_id === access.userId && row.role === args.role && !row.revoked_at)) return fail(403);
      Object.assign(input, { conversation_id: conversation, key });
    }
    if (action === 'signal') {
      if (!key || !['offer','answer','candidate'].includes(String(args.kind)) || !record(args.payload)) return fail(400);
      Object.assign(input, { key, kind: args.kind, payload: args.payload });
    }
    if (action === 'status' || action === 'ice') {
      const cursor = args.cursor ?? 0;
      if (typeof cursor !== 'number' || !Number.isSafeInteger(cursor) || cursor < 0) return fail(400);
      const status = await callRpc(config, token, 'call_status_v2', { p_call_id: id, p_cursor: cursor });
      if (!status.ok) return fail(status.status === 403 ? 403 : 409);
      const snapshot = record(status.data);
      const call = record(snapshot?.call);
      if (!call || call.id !== id || ![call.caller_id, call.callee_id].includes(access.userId)) return fail(403);
      if (action === 'status') return { ok: true as const, data: snapshot };
      if (call.state !== 'accepted' || snapshot?.enabled !== true) return fail(403);
      const relay = await callBillingFunction(config, token, 'hocalist-call-ice', input);
      const servers = relay.ok ? record(relay.data)?.iceServers : null;
      if (!Array.isArray(servers) || !servers.length) return fail(503);
      return { ok: true as const, data: { iceServers: servers, iceTransportPolicy: 'relay' } };
    }
    if (typeof action !== 'string' || !['incoming','invite','accept','decline','end','signal'].includes(action)) return fail(400);
    const result = await callRpc(config, token, 'call_command', { p_action: action, p_input: input });
    if (!result.ok && result.message.includes('call_rate_limit')) return fail(429);
    if (!result.ok) return fail(result.status === 403 ? 403 : 409);
    return { ok: true as const, data: record(result.data) };
  });
}
