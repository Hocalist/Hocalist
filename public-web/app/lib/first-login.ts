import { callRpc, type SiteConfig } from './website-session';
import { uuidHint } from './website-rules';

import { agreementVersion } from './agreement-policy';

export async function firstLoginAgreement(config: SiteConfig, token: string, accept: boolean) {
  if (!token) return { ok: false as const, status: 401 };
  const failure = { ok: false as const, status: 503 };
  try {
    const user = await fetch(config.url + '/auth/v1/user', {
      headers: { apikey: config.anonKey, Authorization: 'Bearer ' + token },
      cache: 'no-store', signal: AbortSignal.timeout(10000),
    });
    if (!user.ok) return user.status === 401 ? { ok: false as const, status: 401 } : failure;
    const id = uuidHint((await user.json()).id);
    if (!id) return failure;
    const receipt = await callRpc(config, token, 'first_login_agreement', {
      p_user: id, p_version: agreementVersion, p_accept: accept,
    });
    if (!receipt.ok) return receipt.status === 401 ? { ok: false as const, status: 401 } : failure;
    if (typeof receipt.data !== 'boolean') return failure;
    return { ok: true as const, id, accepted: receipt.data };
  } catch {
    return failure;
  }
}
