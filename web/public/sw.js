self.addEventListener('push',event=>{
  const body=event.data?.json().body || '今日の復習があります。';
  event.waitUntil(self.registration.showNotification('暗記カード',{body,tag:'daily-study',icon:'/habit.svg'}));
});
self.addEventListener('notificationclick',event=>{
  event.notification.close();
  event.waitUntil(self.clients.openWindow('/review'));
});
