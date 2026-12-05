import { NextResponse } from 'next/server';
import { dashboardCache, dashboardSession } from '../../../lib/dashboard-session';
import { dashboardAccess, record } from '../../../lib/marketplace-dashboard';
import { callRpc } from '../../../lib/website-session';
import { uuidHint } from '../../../lib/website-rules';

export async function GET() {
  if (process.env.HOCALIST_PRIVATE_REVIEWS !== 'true') {
    return NextResponse.json({ ok: false }, { status: 404, headers: dashboardCache });
  }
  return dashboardSession(async (config, token) => {
    const access = await dashboardAccess(config, token);
    if (!access.ok) return access;
    const seller = access.memberships.seller;
    if (!seller) return { ok: false as const, status: 403 };

    const result = await callRpc(config, token, 'seller_public_reputation', {
      p_seller_profile: seller,
    });
    if (!result.ok) return { ok: false as const, status: result.status === 401 ? 401 : 503 };
    const reputation = record(result.data);
    if (reputation?.seller_profile_id !== seller ||
        reputation.available !== true || !Array.isArray(reputation.reviews)) {
      return { ok: false as const, status: 503 };
    }
    const reviews = reputation.reviews.flatMap(value => {
      const review = record(value);
      const id = uuidHint(review?.id);
      const rating = review?.rating;
      if (!id || !review || typeof rating !== 'number' || !Number.isInteger(rating) ||
          rating < 1 || rating > 5 || typeof review.body !== 'string' ||
          typeof review.reviewer_label !== 'string') return [];
      return [{ id, rating, body: review.body, reviewer: review.reviewer_label }];
    });
    return { ok: true as const, reviews };
  });
}
