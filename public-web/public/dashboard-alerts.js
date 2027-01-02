self.addEventListener('push',event=>{
  let data;
  try {data=event.data.json()} catch {return}
  const messages={new_message:'New message',new_offer:'New offer',meeting_update:'Meetup update',request_update:'Request update'};
  if(!Object.hasOwn(messages,data.kind)||!/^[a-f0-9-]{36}$/.test(data.id))return;
  event.waitUntil(self.registration.showNotification('Hocalist',{
    body:messages[data.kind]+'. Open Hocalist to see the details.',tag:'hocalist-'+data.id,icon:'/icon.png'
  }));
});
self.addEventListener('notificationclick',event=>{
  event.notification.close();
  event.waitUntil((async()=>{
    const tabs=await self.clients.matchAll({type:'window',includeUncontrolled:true});
    const tab=tabs.find(c=>new URL(c.url).pathname.startsWith('/dashboard'));
    if(tab) return tab.focus();
    return self.clients.openWindow('/dashboard');
  })());
});
