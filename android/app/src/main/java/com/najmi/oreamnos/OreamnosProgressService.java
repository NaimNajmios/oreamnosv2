package com.najmi.oreamnos;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.content.pm.ServiceInfo;
import android.os.Build;
import android.os.IBinder;
import android.util.Log;

import androidx.annotation.Nullable;
import androidx.core.app.NotificationCompat;

/**
 * Null-safe foreground service for generation and model-download keep-alive.
 *
 * The flutter_local_notifications service dereferences a possibly-null Intent
 * in onStartCommand, which kills the whole app process when Android restarts a
 * service with no intent. This service never touches a null intent: it stops
 * itself instead, so losing the keep-alive can never close the app.
 */
public class OreamnosProgressService extends Service {
    private static final String TAG = "OreamnosProgress";

    public static final String CHANNEL_ID = "oreamnos_generation_progress";
    public static final int NOTIFICATION_ID = 1002;
    public static final String EXTRA_TITLE = "title";
    public static final String EXTRA_BODY = "body";

    @Override
    public int onStartCommand(Intent intent, int flags, int startId) {
        // Android may deliver a null intent (sticky restart, OEM quirk).
        // Bail out instead of dereferencing it.
        if (intent == null) {
            stopSelf();
            return START_NOT_STICKY;
        }
        final String title = intent.getStringExtra(EXTRA_TITLE);
        if (title == null || title.isEmpty()) {
            stopSelf();
            return START_NOT_STICKY;
        }
        final String body = intent.getStringExtra(EXTRA_BODY);

        try {
            createChannel();
            Notification notification = new NotificationCompat.Builder(this, CHANNEL_ID)
                    .setContentTitle(title)
                    .setContentText(body == null ? "" : body)
                    .setSmallIcon(android.R.drawable.stat_notify_sync)
                    .setOngoing(true)
                    .setAutoCancel(false)
                    .setOnlyAlertOnce(true)
                    .setPriority(NotificationCompat.PRIORITY_LOW)
                    .setCategory(NotificationCompat.CATEGORY_PROGRESS)
                    .build();
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                        NOTIFICATION_ID,
                        notification,
                        ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC
                );
            } else {
                startForeground(NOTIFICATION_ID, notification);
            }
        } catch (Throwable t) {
            // A rejected start must degrade to normal priority, never kill us.
            Log.w(TAG, "Could not start the progress foreground service", t);
            stopSelf();
            return START_NOT_STICKY;
        }
        return START_NOT_STICKY;
    }

    private void createChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return;
        NotificationManager manager =
                (NotificationManager) getSystemService(Context.NOTIFICATION_SERVICE);
        if (manager == null || manager.getNotificationChannel(CHANNEL_ID) != null) {
            return;
        }
        NotificationChannel channel = new NotificationChannel(
                CHANNEL_ID,
                "Generation in progress",
                NotificationManager.IMPORTANCE_LOW
        );
        channel.setDescription(
                "Keeps generation and model downloads running in the background"
        );
        channel.setSound(null, null);
        channel.enableVibration(false);
        manager.createNotificationChannel(channel);
    }

    @Override
    public void onDestroy() {
        try {
            stopForeground(STOP_FOREGROUND_REMOVE);
        } catch (Throwable ignored) {
        }
        super.onDestroy();
    }

    @Nullable
    @Override
    public IBinder onBind(Intent intent) {
        return null;
    }
}
