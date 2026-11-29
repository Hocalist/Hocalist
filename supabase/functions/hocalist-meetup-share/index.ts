const project = Deno.env.get('SUPABASE_URL') ?? '';
const service = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
const privateHeaders = {'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff'};
const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;

Deno.serve(async (request) => {
  if (request.method !== 'POST') return new Response(null, {status: 405, headers: privateHeaders});
  if (!project || !service) return new Response(null, {status: 503, headers: privateHeaders});
  const unavailable = () => new Response(null, {status: 404, headers: privateHeaders});
  try {
    const length = Number(request.headers.get('Content-Length'));
    if (!Number.isInteger(length) || length < 1 || length > 512) return unavailable();
    const {token, code, photo} = await request.json();
    if (typeof token !== 'string' || !/^[0-9a-f]{64}$/.test(token) ||
        typeof code !== 'string' || !/^[0-9a-f]{12}$/.test(code)) return unavailable();
    const headers = {apikey: service, Authorization: 'Bearer ' + service};
    const validation = await fetch(project + '/rest/v1/rpc/meetup_share_view', {
      method: 'POST', headers: {...headers, 'Content-Type': 'application/json', 'Content-Profile': 'hocalist'},
      body: JSON.stringify({p_token: token, p_code: code}), signal: AbortSignal.timeout(8000),
    });
    if (!validation.ok) {
      await validation.body?.cancel();
      return unavailable();
    }
    const data = await validation.json();
    if (!data || typeof data !== 'object') return unavailable();
    const {photo_owner, photo_media, ...view} = data;
    const hasPhoto = typeof photo_owner === 'string' && uuid.test(photo_owner) &&
      typeof photo_media === 'string' && uuid.test(photo_media);
    if (photo === true) {
      if (!hasPhoto) return unavailable();
      const avatar = await fetch(project + '/storage/v1/object/hocalist-images/' + photo_owner + '/' + photo_media + '.jpg', {
        headers, signal: AbortSignal.timeout(8000),
      });
      if (!avatar.ok) {
        await avatar.body?.cancel();
        return unavailable();
      }
      return new Response(avatar.body, {headers: {...privateHeaders, 'Content-Type': 'image/jpeg'}});
    }
    return Response.json({...view, has_photo: hasPhoto}, {headers: privateHeaders});
  } catch {
    return unavailable();
  }
});
