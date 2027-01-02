import { dashboardAccess, record } from '../../../lib/marketplace-dashboard';
import { dashboardCache, dashboardSession } from '../../../lib/dashboard-session';
import { callRpc, HOCALIST_SCHEMA } from '../../../lib/website-session';
import { uuidHint } from '../../../lib/website-rules';
import { desktopBalanceMinor } from '../../../lib/desktop-billing';

export async function GET(request: Request) {
  const params = new URL(request.url).searchParams;
  const role = params.get('role');
  if (role !== 'buyer' && role !== 'seller') {
    return Response.json({ ok: false }, { status: 400, headers: dashboardCache });
  }
  return dashboardSession(async (config, token) => {
    const access = await dashboardAccess(config, token);
    if (!access.ok) return access;
    const membership = access.memberships[role];
    if (!membership) return { ok: false as const, status: 403 };
    if (params.get('view') === 'home-summary') {
      if (role !== 'seller') return { ok: false as const, status: 403 };
      const [reputation, wallet] = await Promise.all([
        callRpc(config, token, 'seller_public_reputation', { p_seller_profile: membership }),
        callRpc(config, token, 'commercial_credit_wallet'),
      ]);
      const result = reputation.ok ? record(reputation.data) : null;
      const own = result?.seller_profile_id === membership && result.available === true ? result : null;
      const sales = count(own?.completed_deals);
      const ratings = count(own?.rating_count);
      const sum = count(own?.rating_sum);
      const average = ratings && sum !== null ? sum / ratings : null;
      return { ok: true as const, confirmedSales: sales, ratingCount: ratings,
        averageRating: average !== null && average >= 1 && average <= 5 ? average : null,
        balanceMinor: wallet.ok ? desktopBalanceMinor(record(wallet.data)) : null,
        complimentary: wallet.ok ? count(record(wallet.data)?.complimentary_remaining) : null,
      };
    }
    const query = new URLSearchParams({ select: 'display_name', membership_id: 'eq.' + membership, limit: '1' });
    const [profile, avatar, health] = await Promise.all([
      fetch(config.url + '/rest/v1/role_profiles?' + query, {
        headers: { apikey: config.anonKey, Authorization: 'Bearer ' + token, 'Accept-Profile': HOCALIST_SCHEMA },
        cache: 'no-store', signal: AbortSignal.timeout(10000),
      }).then(async response => response.ok ? record((await response.json())[0]) : null).catch(() => null),
      callRpc(config, token, 'member_avatar', { p_membership: membership }),
      role === 'seller' ? callRpc(config, token, 'account_health_status') : null,
    ]);
    const result = avatar.ok ? record(avatar.data) : null;
    return { ok: true as const,
      displayName: typeof profile?.display_name === 'string' ? profile.display_name.trim() : null,
      mediaId: result?.membership_id === membership ? uuidHint(result.image_media_id) : null,
      health: health?.ok ? record(health.data)?.review_status ?? null : null,
    };
  });
}

function count(value: unknown) {
  return typeof value === 'number' && Number.isSafeInteger(value) && value >= 0 ? value : null;
}
