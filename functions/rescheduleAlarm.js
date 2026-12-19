import {onCall} from "firebase-functions/v2/https";
import * as logger from "firebase-functions/logger";
import admin from "firebase-admin";

if (!admin.apps.length) {
  admin.initializeApp();
}
const db = admin.firestore();

export const rescheduleAlarm = onCall(async (request, context) => {
  const {firestoreAlarmId, changedByUserId} = request.data;
  try {
    const alarmDocSnap =
    await db.collection("sharedAlarms")
        .doc(firestoreAlarmId).get();
    const alarmData = alarmDocSnap.data();

    if (!alarmData) {
      return {success: false, message: "Alarm not found"};
    }

    const {offsetDetails: sharedUserOffsetDetails = []} = alarmData;

    if (sharedUserOffsetDetails.length === 0) {
      return {success: false, message: "No users found"};
    }

    const changedUserDocSnap =
    await db.collection("users")
        .doc(changedByUserId).get();
    const changedUserData = changedUserDocSnap.data();
    const changedUserName = changedUserData?.fullName || "Someone";

    const updatedMainAlarmTime = alarmData.alarmTime || alarmData.mainAlarmTime;
    logger.info(`🕐 Using updated main alarm time: ${updatedMainAlarmTime}`);

    let baseDays = "";
    if (Array.isArray(alarmData.days) && alarmData.days.length === 7) {
      baseDays = [alarmData.days[6], ...alarmData.days.slice(0, 6)]
          .map((day) => (day ? "1" : "0"))
          .join("");
    }
    const alarmDate = typeof alarmData.alarmDate === "string" ?
      alarmData.alarmDate.trim() :
      "";
    const ringOn =
      (alarmData.ringOn === true || alarmData.ringOn === 1).toString();
    const updateTime = alarmDocSnap.updateTime;
    const sourceRevision = updateTime ?
      `${updateTime.seconds}` +
        updateTime.nanoseconds.toString().padStart(9, "0") :
      "";

    const messages = [];

    for (const userOffset of sharedUserOffsetDetails) {
      const userId = userOffset.userId;

      let triggerTimeForUser = updatedMainAlarmTime;
      let personalOffsetMinutes = 0;
      const offsetMinutes = Math.trunc(Number(userOffset.offsetDuration));

      if (Number.isFinite(offsetMinutes) && offsetMinutes > 0) {
        personalOffsetMinutes = userOffset.isOffsetBefore ?
          -offsetMinutes :
          offsetMinutes;
        const [hours, minutes] = updatedMainAlarmTime.split(":").map(Number);
        let totalMinutes = hours * 60 + minutes + personalOffsetMinutes;

        totalMinutes = ((totalMinutes % 1440) + 1440) % 1440;

        const newHours = Math.floor(totalMinutes / 60);
        const newMinutes = totalMinutes % 60;
        triggerTimeForUser = `${newHours.toString().padStart(2, "0")}:` +
          `${newMinutes.toString().padStart(2, "0")}`;
      }

      logger.info(`👤 User ${userId}: Main time ${updatedMainAlarmTime} → ` +
        `Trigger time ${triggerTimeForUser}`);

      const userDocSnap = await db.collection("users").doc(userId).get();
      const userData = userDocSnap.data();
      const token = userData?.fcmToken;

      if (!token) {
        logger.warn(`User token not found for userId: ${userId}`);
        continue;
      }

      const payload = {
        type: "rescheduleAlarm",
        alarmId: firestoreAlarmId,
        firestoreAlarmId: firestoreAlarmId,
        newAlarmTime: triggerTimeForUser,
        ownerName: changedUserName,
        isLocation: alarmData.isLocationEnabled.toString(),
        isActivity: alarmData.isActivityEnabled.toString(),
        isWeather: alarmData.isWeatherEnabled.toString(),
        location: alarmData.location,
        weatherTypes: JSON.stringify(alarmData.weatherTypes),
        triggerTime: triggerTimeForUser,
        baseDays,
        alarmDate,
        ringOn,
        personalOffsetMinutes: personalOffsetMinutes.toString(),
        sourceRevision,
      };

      let message;

      if (userId === changedByUserId) {
        // Send silent notification to changed user to reschedule alarm
        message = {
          token,
          android: {priority: "high"},
          apns: {
            headers: {
              "apns-priority": "10",
              "apns-push-type": "background",
            },
            payload: {
              aps: {contentAvailable: true},
            },
          },
          data: {silent: "true", ...payload},
        };
      } else {
        message = {
          token,
          android: {
            priority: "high",
            data: {silent: "false", ...payload},
            notification: {
              title: "Shared Alarm Updated! 🔔",
              body: `${changedUserName} updated the alarm time to ` +
                `${triggerTimeForUser}`,
              priority: "high",
              channelId: "alarm_updates",
            },
          },
          apns: {
            headers: {
              "apns-priority": "10",
              "apns-push-type": "alert",
            },
            payload: {
              aps: {
                alert: {
                  title: "Shared Alarm Updated! 🔔",
                  body: `${changedUserName} updated the alarm time to ` +
                    `${triggerTimeForUser}`,
                },
                sound: "default",
                contentAvailable: true,
              },
            },
          },
          data: {silent: "false", ...payload},
        };
      }

      messages.push(message);

      const dataOnlyMessage = {
        token,
        android: {
          priority: "high",
          data: {silent: "true", ...payload},
        },
        apns: {
          headers: {
            "apns-priority": "10",
            "apns-push-type": "background",
          },
          payload: {
            aps: {
              contentAvailable: true,
            },
          },
        },
        data: {silent: "true", ...payload},
      };

      messages.push(dataOnlyMessage);
      logger.info(`📨 Added 2 messages (notification + data-only) for ` +
        `user ${userId}`);
    }

    if (messages.length > 0) {
      logger.info(`📤 Sending reschedule notifications to ` +
        `${messages.length} messages (${sharedUserOffsetDetails.length} ` +
        `users) for alarm ${firestoreAlarmId}`);
      const response = await admin.messaging().sendEach(messages);

      logger.info(`✅ Reschedule notifications sent: ` +
        `${response.successCount}/${messages.length} successful`);
      if (response.failureCount > 0) {
        logger.warn(`❌ ${response.failureCount} messages failed:`);
        response.responses.forEach((resp, index) => {
          if (!resp.success) {
            logger.warn(`   Message ${index}: ` +
              `${resp.error?.message || "Unknown error"}`);
          }
        });
      }

      return {
        success: true,
        sentTo: sharedUserOffsetDetails.length,
        successCount: response.successCount,
        totalMessages: messages.length,
      };
    } else {
      return {success: false, message: "No valid tokens found"};
    }
  } catch (error) {
    logger.error("Error sending reschedule notification", error);
    throw new Error("Failed to send notification");
  }
});
