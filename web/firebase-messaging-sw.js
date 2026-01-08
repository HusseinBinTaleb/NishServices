// Give the service worker access to Firebase Messaging.
importScripts('https://www.gstatic.com/firebasejs/8.10.1/firebase-app.js');
importScripts('https://www.gstatic.com/firebasejs/8.10.1/firebase-messaging.js');

// Initialize the Firebase app in the service worker by passing in
// your app's Firebase config object.
// https://firebase.google.com/docs/web/setup#config-object
firebase.initializeApp({
    apiKey: "AIzaSyCsQ1ZL8Z3BXuOEmWlqcrF6K3BfnwtMX08",
    authDomain: "nishservices-1673d.firebaseapp.com",
    projectId: "nishservices-1673d",
    storageBucket: "nishservices-1673d.firebasestorage.app",
    messagingSenderId: "221882275970",
    appId: "1:221882275970:web:efbab49f9a4b7be160fc9b",
    measurementId: "G-4GFFNG5ZQK"
});

// Retrieve an instance of Firebase Messaging so that it can handle background
// messages.
const messaging = firebase.messaging();

messaging.onBackgroundMessage((payload) => {
    console.log('[firebase-messaging-sw.js] Received background message ', payload);
    // Customize notification here
    const notificationTitle = payload.notification.title;
    const notificationOptions = {
        body: payload.notification.body,
        icon: '/icons/nish-192.png'
    };

    self.registration.showNotification(notificationTitle, notificationOptions);
});
