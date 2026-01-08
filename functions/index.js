const functions = require("firebase-functions/v1");
const admin = require("firebase-admin");

admin.initializeApp();

/**
 * Triggered when a new document is created in the 'notifications_queue' collection.
 * It sends the notification via FCM and then deletes the queue document.
 */
exports.sendNotificationOnCreate = functions.firestore
    .document("notifications_queue/{docId}")
    .onCreate(async (snap, context) => {
        const data = snap.data();

        // Validate data
        if (!data.token || !data.title || !data.body) {
            console.log("❌ Invalid notification data detected. Skipping.");
            return;
        }

        const payload = {
            token: data.token,
            notification: {
                title: data.title,
                body: data.body,
            },
            android: {
                priority: "high",
                notification: {
                    sound: "default",
                    channelId: "high_importance_channel",
                },
            },
            apns: {
                payload: {
                    aps: {
                        sound: "default",
                        contentAvailable: true,
                    },
                },
            },
        };

        try {
            // Send the message
            const response = await admin.messaging().send(payload);
            console.log("✅ Notification sent successfully:", response);

            // Cleanup: Delete the queue document after successful sending
            await snap.ref.delete();
            console.log("🗑️ Queue document deleted.");
            return { success: true };
        } catch (error) {
            console.error("❌ Error sending notification:", error);
            // We don't delete the document if it failed, so we can retry or investigate
            return { success: false, error: error.message };
        }
    });
