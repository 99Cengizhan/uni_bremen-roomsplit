importScripts('https://www.gstatic.com/firebasejs/10.8.0/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/10.8.0/firebase-messaging-compat.js');

firebase.initializeApp({
  apiKey: "AIzaSyA5rRzudtfCCyITqhUtWBn96bHXn9h3stA",
  authDomain: "roomsplit-30f30.firebaseapp.com",
  projectId: "roomsplit-30f30",
  storageBucket: "roomsplit-30f30.appspot.com",
  messagingSenderId: "423758514773",
  appId: "1:423758514773:web:f6e15b94197650cc0522dc",
  measurementId: "G-7G7Q5KTM8G"
});

const messaging = firebase.messaging();

messaging.onBackgroundMessage((payload) => {
  console.log('[firebase-messaging-sw.js] Received background message ', payload);
  
  const notificationTitle = payload.notification?.title || 'Neue Nachricht';
  const notificationOptions = {
    body: payload.notification?.body || 'Sie haben eine neue Nachricht erhalten',
    icon: payload.notification?.icon || '/icons/Icon-192.png'
  };

  return self.registration.showNotification(notificationTitle, notificationOptions);
});