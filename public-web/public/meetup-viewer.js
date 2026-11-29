(() => {
  const token = location.hash.slice(1);
  const element = (id) => document.getElementById(id);
  const status = element('status');
  const panel = element('details');
  const map = element('map');
  const photo = element('photo');
  let photoUrl;
  let timer;

  const clearPhoto = () => {
    photo.hidden = true;
    photo.removeAttribute('src');
    if (photoUrl) URL.revokeObjectURL(photoUrl);
    photoUrl = undefined;
  };

  const clearDetails = () => {
    panel.hidden = true;
    map.hidden = true;
    map.removeAttribute('href');
    for (const id of ['time', 'place', 'profile', 'vehicle', 'location']) {
      element(id).textContent = '';
    }
    clearPhoto();
  };

  function get(photoOnly = false) {
    return fetch(location.pathname, {
      method: 'POST', cache: 'no-store', referrerPolicy: 'no-referrer',
      headers: {'Content-Type': 'application/json'},
      body: JSON.stringify({token, photo: photoOnly}),
      signal: AbortSignal.timeout(12000),
    });
  }

  async function refresh() {
    try {
      const response = await get();
      if (response.status === 404) {
        clearDetails();
        status.textContent = 'This meetup link is unavailable or has expired.';
        return;
      }
      if (!response.ok) throw Error('unavailable');
      const info = await response.json();
      status.textContent = '';
      panel.hidden = false;
      element('time').textContent = 'Meetup time · ' + new Intl.DateTimeFormat(undefined, {
        dateStyle: 'medium', timeStyle: 'short', timeZone: info.timezone,
      }).format(new Date(info.time)) + ' (' + info.timezone + ')';
      element('place').textContent = info.place || 'Meetup location unavailable';
      const role = info.counterpart_role === 'seller' ? 'Seller' : 'Buyer';
      element('profile').textContent = info.display_name ? role + ' · ' + info.display_name : '';
      element('vehicle').textContent = info.vehicle
        ? role + ' says they’ll arrive in a ' + [info.vehicle.color, info.vehicle.make, info.vehicle.model].join(' ')
        : '';
      if (!info.has_photo) clearPhoto();
      else if (!photoUrl) {
        const response = await get(true);
        if (response.ok) {
          photoUrl = URL.createObjectURL(await response.blob());
          photo.src = photoUrl;
          photo.hidden = false;
        }
      }
      if (Number.isFinite(info.latitude) && Number.isFinite(info.longitude)) {
        map.href = 'https://www.google.com/maps/search/?api=1&query=' +
          encodeURIComponent(info.latitude + ',' + info.longitude);
        map.hidden = false;
        element('location').textContent = 'Live location last updated at ' +
          new Date(info.updated_at).toLocaleTimeString();
      } else {
        map.hidden = true;
        map.removeAttribute('href');
        element('location').textContent = info.live_location
          ? 'Waiting for a fresh location update.' : 'Live location is off.';
      }
      timer = setTimeout(refresh, 15000);
    } catch {
      clearDetails();
      status.textContent = 'The connection was interrupted.';
      timer = setTimeout(refresh, 15000);
    }
  }

  if (!/^[0-9a-f]{64}$/.test(token)) {
    status.textContent = 'Open the original meetup link to continue.';
    return;
  }

  refresh();
  addEventListener('pagehide', () => {
    clearTimeout(timer);
    clearDetails();
  });
  addEventListener('pageshow', (event) => {
    if (event.persisted) {
      clearTimeout(timer);
      refresh();
    }
  });
})();
