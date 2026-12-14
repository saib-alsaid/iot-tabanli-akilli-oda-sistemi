// web/firebase-messaging-sw.js
// Firebase Cloud Messaging Service Worker for Web

importScripts("https://www.gstatic.com/firebasejs/10.7.0/firebase-app-compat.js");
importScripts("https://www.gstatic.com/firebasejs/10.7.0/firebase-messaging-compat.js");

firebase.initializeApp({
  // TODO (public build): fill with your Web API key from Firebase Console
  // Project Settings, or regenerate this file with: flutterfire configure
  apiKey: "YOUR_FIREBASE_WEB_API_KEY",
  appId: "YOUR_FIREBASE_WEB_APP_ID",
  messagingSenderId: "369244402090",
  projectId: "iot-tabanli-akilli-oda-sistemi",
  authDomain: "iot-tabanli-akilli-oda-sistemi.firebaseapp.com",
  databaseURL: "https://iot-tabanli-akilli-oda-sistemi-default-rtdb.firebaseio.com",
  storageBucket: "iot-tabanli-akilli-oda-sistemi.firebasestorage.app"
});

const messaging = firebase.messaging();

messaging.onBackgroundMessage(function(payload) {
  console.log("[firebase-messaging-sw.js] Background message received: ", payload);
  const notificationTitle = payload.notification ? payload.notification.title : "Akıllı Oda Bildirimi";
  const notificationOptions = {
    body: payload.notification ? payload.notification.body : "",
    icon: "/favicon.png",
    data: payload.data || {}
  };

  return self.registration.showNotification(notificationTitle, notificationOptions);
});
